// Header stats, legend, force graph, colour modes, inspector, DugganUSA search.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// HEADER STATS
// ═══════════════════════════════════════════════════════════════

function renderStats() {
  const s = reportData.summary;
  document.getElementById('stats').innerHTML = `
    <div class="stat"><span class="stat-val">${s.total_entities}</span> entities</div>
    <div class="stat" title="Documented: at least one evidence citation resolves to a registered document (ADR-007)"><span class="stat-val ${s.undocumented_entities > 0 ? 'stat-bad' : ''}">${s.total_entities - s.undocumented_entities}/${s.total_entities}</span> documented</div>
    <div class="stat"><span class="stat-val stat-bad">${s.orphan_entities}</span> orphans</div>
    <div class="stat"><span class="stat-val stat-bad">${s.unidirectional_connections}</span> one-way</div>
    <div class="stat"><span class="stat-val">${analysisData.hop_distance.from_epstein.reachability.total_reachable}</span> reachable from Epstein</div>
  `;
}

// Fill <span data-count="..."> figures in static prose from loaded data.
// scripts/check_counts.py checks the literal fallbacks against the same keys.
function renderDataCounts() {
  const counts = {
    entities: graphData.nodes.length,
    connections: graphData.links.length,
    one_way: reportData.summary?.unidirectional_connections,
    clusters: Object.keys(reportData.coverage?.clusters || {}).length,
    communities: networkxData?.communities?.length,
    documented: graphData.nodes.filter(n => n.documented).length,
    documents: Object.keys(docsData || {}).length,
    duggan_docs: Object.values(docsData || {}).filter(d => d.source === 'DOJ EFTA via DugganUSA').length,
    connection_pairs: reportData.summary?.connection_pairs,
    unevidenced_connections: reportData.summary?.unevidenced_connections,
  };
  document.querySelectorAll('[data-count]').forEach(el => {
    const v = counts[el.dataset.count];
    if (Number.isFinite(v) && v > 0) el.textContent = v;
  });
}

// ═══════════════════════════════════════════════════════════════
// LEGEND
// ═══════════════════════════════════════════════════════════════

function renderLegend() {
  const clusters = reportData.coverage.clusters;
  document.getElementById('legend').innerHTML = Object.entries(clusters)
    .sort((a,b) => b[1] - a[1])
    .map(([c, n]) => `<div class="legend-item"><div class="legend-dot" style="background:${CLUSTER_COLORS[c] || '#636e72'}"></div>${c} (${n})</div>`)
    .join('') + undocLegendItem();
}

// ═══════════════════════════════════════════════════════════════
// FORCE GRAPH
// ═══════════════════════════════════════════════════════════════

function renderGraph() {
  const container = document.getElementById('graph-container');
  const width = container.clientWidth;
  const height = container.clientHeight;

  // Deduplicate links: keep one per pair, prefer bidirectional
  const linkMap = new Map();
  graphData.links.forEach(l => {
    const key = [l.source, l.target].sort().join('--');
    const existing = linkMap.get(key);
    if (!existing || l.bidirectional) {
      linkMap.set(key, {...l, bidirectional: l.bidirectional || (existing && existing.bidirectional)});
    }
  });
  const links = Array.from(linkMap.values());

  // A group, not an image: the nodes inside it take keyboard focus.
  const svg = d3.select('#graph-container').append('svg')
    .attr('viewBox', [0, 0, width, height])
    .attr('role', 'group').attr('aria-label', 'Network graph: Tab moves between entities, Enter or Space selects one');

  // Zoom
  const g = svg.append('g');
  svg.call(d3.zoom().scaleExtent([0.1, 8]).on('zoom', e => g.attr('transform', e.transform)));

  // Simulation
  const sim = d3.forceSimulation(graphData.nodes)
    .force('link', d3.forceLink(links).id(d => d.id).distance(80))
    .force('charge', d3.forceManyBody().strength(-120))
    .force('center', d3.forceCenter(width/2, height/2))
    .force('collision', d3.forceCollide().radius(d => nodeRadius(d) + 2))
    .force('x', d3.forceX(width/2).strength(0.03))
    .force('y', d3.forceY(height/2).strength(0.03));

  // Links
  const link = g.append('g').selectAll('line')
    .data(links).join('line')
    .attr('class', d => `link ${d.bidirectional ? 'bidirectional' : ''}`)
    .attr('stroke', d => d.bidirectional ? '#3a3a5a' : '#2a2a3a')
    .attr('stroke-width', d => d.bidirectional ? 1.5 : 0.8)
    .attr('stroke-dasharray', d => d.bidirectional ? null : '4,3');

  // Nodes
  const node = g.append('g').selectAll('g')
    .data(graphData.nodes).join('g')
    .attr('class', 'node')
    .attr('tabindex', 0)
    .attr('role', 'button')
    .attr('aria-label', d => `${d.name}, ${d.degree} connections`)
    .on('keydown', (e, d) => {
      if (e.key !== 'Enter' && e.key !== ' ') return;
      e.preventDefault();
      selectNode(d);
    })
    .call(d3.drag().on('start', dragStart).on('drag', dragging).on('end', dragEnd));

  // Node circles
  node.append('circle')
    .attr('r', d => nodeRadius(d))
    .attr('fill', d => CLUSTER_COLORS[d.cluster] || '#636e72')
    .attr('fill-opacity', d => d.documented ? 0.9 : 0.25)
    .classed('undoc-mark', isUndoc)
    .attr('stroke', d => {
      if (d.gap_count >= 3) return '#f85149';
      if (d.gap_count >= 1) return '#f0ad4e';
      return CLUSTER_COLORS[d.cluster] || '#636e72';
    })
    .on('click', (e, d) => selectNode(d))
    .on('mouseover', (e, d) => showTooltip(e, d))
    .on('mouseout', hideTooltip);

  // Labels for larger nodes
  node.filter(d => d.degree >= 8)
    .append('text')
    .attr('dx', d => nodeRadius(d) + 3)
    .attr('dy', 3)
    .text(d => d.name);

  // Simulation tick
  sim.on('tick', () => {
    link
      .attr('x1', d => d.source.x).attr('y1', d => d.source.y)
      .attr('x2', d => d.target.x).attr('y2', d => d.target.y);
    node.attr('transform', d => `translate(${d.x},${d.y})`);
  });

  function nodeRadius(d) {
    return Math.max(3, Math.min(20, Math.sqrt(d.degree) * 2.5));
  }

  function dragStart(e, d) { if (!e.active) sim.alphaTarget(0.3).restart(); d.fx = d.x; d.fy = d.y; }
  function dragging(e, d) { d.fx = e.x; d.fy = e.y; }
  function dragEnd(e, d) { if (!e.active) sim.alphaTarget(0); d.fx = null; d.fy = null; }

  // Store references for highlighting
  window._graphLink = link;
  window._graphNode = node;
  window._graphSim = sim;

  // Graph color mode controls
  document.querySelectorAll('#graph-controls button[data-color]').forEach(btn => {
    btn.addEventListener('click', () => recolorNodes(btn.dataset.color));
  });
  // Domain filter controls
  document.querySelectorAll('#graph-controls button[data-domain]').forEach(btn => {
    btn.addEventListener('click', () => filterByDomain(btn.dataset.domain));
  });

  // Tooltip element
  const tooltip = d3.select('body').append('div').attr('class', 'tooltip').style('display', 'none');
  function showTooltip(e, d) {
    tooltip.style('display', 'block')
      .style('left', (e.pageX + 12) + 'px').style('top', (e.pageY - 12) + 'px')
      .html(`<strong>${esc(d.name)}</strong> [${esc(d.cluster)}]<br>
        ${d.degree} connections / ${d.gap_count} gaps
        ${d.mention_count > 0 ? '<br>' + fmtMentions(d.mention_count) + ' corpus mentions' : ''}
        ${isUndoc(d) ? '<br><em>No registered document yet</em>' : ''}`);
  }
  function hideTooltip() { tooltip.style('display', 'none'); }
}

// ═══════════════════════════════════════════════════════════════
// GRAPH COLOR MODES
// ═══════════════════════════════════════════════════════════════

function recolorNodes(mode) {
  currentColorMode = mode;
  document.querySelectorAll('#graph-controls button[data-color]').forEach(b =>
    b.classList.toggle('active', b.dataset.color === mode));

  window._graphNode.select('circle')
    .transition().duration(400)
    .attr('fill', d => {
      if (mode === 'communities') {
        const comm = networkxData?.nodes?.[d.id]?.community;
        return comm !== undefined && comm >= 0 ? COMMUNITY_COLORS[comm % COMMUNITY_COLORS.length] : '#333';
      }
      if (mode === 'bottleneck') {
        const score = bottleneckScores[d.id] || 0;
        return score > 0 ? d3.interpolateYlOrRd(0.2 + 0.8 * score / maxBottleneck) : '#1a1a2a';
      }
      return CLUSTER_COLORS[d.cluster] || '#636e72';
    })
    .attr('fill-opacity', d => {
      if (mode === 'bottleneck') return Math.max(0.15, (bottleneckScores[d.id] || 0) / maxBottleneck);
      if (mode === 'communities') return 0.8;
      return d.documented ? 0.9 : 0.25;
    })
    .attr('stroke', d => {
      if (mode === 'communities') return CLUSTER_COLORS[d.cluster] || '#636e72';
      if (d.gap_count >= 3) return '#f85149';
      if (d.gap_count >= 1) return '#f0ad4e';
      return CLUSTER_COLORS[d.cluster] || '#636e72';
    });

  updateLegend(mode);
}

function updateLegend(mode) {
  const legend = document.getElementById('legend');
  if (mode === 'communities') {
    const commCounts = {};
    Object.values(networkxData?.nodes || {}).forEach(n => {
      commCounts[n.community] = (commCounts[n.community] || 0) + 1;
    });
    const disagreements = Object.entries(networkxData?.nodes || {}).filter(([id, n]) => {
      const node = graphData._nodeMap[id];
      if (!node || n.community < 0) return false;   // -1: in no community
      // Find most common cluster in this community
      const commMembers = Object.entries(networkxData.nodes).filter(([, m]) => m.community === n.community);
      const clusterVotes = {};
      commMembers.forEach(([mid]) => { const mn = graphData._nodeMap[mid]; if (mn) clusterVotes[mn.cluster] = (clusterVotes[mn.cluster] || 0) + 1; });
      const topCluster = Object.entries(clusterVotes).sort((a, b) => b[1] - a[1])[0]?.[0];
      return node.cluster !== topCluster;
    }).length;
    legend.innerHTML = Object.entries(commCounts)
      .sort((a, b) => b[1] - a[1])
      .map(([c, n]) => c < 0
        ? `<div class="legend-item" title="Linked only to the hub, or the hub itself"><div class="legend-dot" style="background:#333"></div>none (${n})</div>`
        : `<div class="legend-item"><div class="legend-dot" style="background:${COMMUNITY_COLORS[c % COMMUNITY_COLORS.length]}"></div>C${c} (${n})</div>`)
      .join('') +
      `<div class="legend-item" style="margin-left:8px;color:#f0ad4e">${disagreements} cluster/community mismatches</div>` + undocLegendItem();
  } else if (mode === 'bottleneck') {
    legend.innerHTML =
      '<div class="legend-item"><div class="legend-dot" style="background:#1a1a2a;border:1px solid #333"></div>0</div>' +
      '<div class="legend-item"><div class="legend-dot" style="background:' + d3.interpolateYlOrRd(0.35) + '"></div>low</div>' +
      '<div class="legend-item"><div class="legend-dot" style="background:' + d3.interpolateYlOrRd(0.6) + '"></div>med</div>' +
      '<div class="legend-item"><div class="legend-dot" style="background:' + d3.interpolateYlOrRd(1.0) + '"></div>high</div><div class="legend-item" style="margin-left:8px;color:#888">betweenness, hub removed</div>' + undocLegendItem();
  } else {
    renderLegend();
  }
  if (linkEvidence) legend.insertAdjacentHTML('beforeend',
    '<div class="legend-item" style="margin-left:8px"><span style="display:inline-block;width:14px;height:2px;background:#4caf50"></span>link cites a document</div>' +
    '<div class="legend-item"><span style="display:inline-block;width:14px;height:2px;background:#f0ad4e;opacity:.5"></span>cites none</div>');
}

// ═══════════════════════════════════════════════════════════════
// DOMAIN FILTER
// ═══════════════════════════════════════════════════════════════

function filterByDomain(domain) {
  currentDomainFilter = domain;
  document.querySelectorAll('#graph-controls button[data-domain]').forEach(b =>
    b.classList.toggle('active', b.dataset.domain === domain));

  const isAll = domain === 'all';

  // Build set of visible node IDs
  const visibleNodes = new Set();
  graphData.nodes.forEach(d => {
    if (isAll || d.id === 'epstein' || nodeDomain(d) === domain) visibleNodes.add(d.id);
  });

  // Also include direct neighbors of visible nodes (1-hop context)
  if (!isAll) {
    graphData.links.forEach(l => {
      const sid = typeof l.source === 'object' ? l.source.id : l.source;
      const tid = typeof l.target === 'object' ? l.target.id : l.target;
      if (visibleNodes.has(sid) || visibleNodes.has(tid)) {
        visibleNodes.add(sid);
        visibleNodes.add(tid);
      }
    });
  }

  // Count for legend
  const domainCount = isAll ? graphData.nodes.length :
    graphData.nodes.filter(d => nodeDomain(d) === domain).length;

  window._graphNode
    .attr('tabindex', d => visibleNodes.has(d.id) ? 0 : -1)   // faded nodes leave the Tab order
    .transition().duration(300)
    .attr('opacity', d => visibleNodes.has(d.id) ? 1 : 0.06);
  window._graphNode.select('text')
    .transition().duration(300)
    .attr('opacity', d => visibleNodes.has(d.id) ? 1 : 0);

  window._graphLink.transition().duration(300)
    .attr('opacity', d => {
      const sid = typeof d.source === 'object' ? d.source.id : d.source;
      const tid = typeof d.target === 'object' ? d.target.id : d.target;
      return (visibleNodes.has(sid) && visibleNodes.has(tid)) ? 1 : 0.03;
    });

  // Update legend with domain info
  if (!isAll) {
    const types = DOMAIN_MAP[domain]?.types || [];
    const legend = document.getElementById('legend');
    legend.innerHTML = `<div class="legend-item" style="color:#aaa">${domain.charAt(0).toUpperCase() + domain.slice(1)}: ${domainCount} entities (${types.join(', ')})</div>` + undocLegendItem();
  } else {
    updateLegend(currentColorMode);
  }
}

// ═══════════════════════════════════════════════════════════════
// NODE SELECTION & INSPECTOR
// ═══════════════════════════════════════════════════════════════

function selectNode(d) {
  selectedNode = d;
  writeHashState();

  // Highlight in graph
  window._graphNode.classed('selected', n => n.id === d.id);
  window._graphLink.classed('highlighted', l =>
    (l.source.id || l.source) === d.id || (l.target.id || l.target) === d.id);

  const entity = entitiesData[d.id];
  const panel = document.getElementById('inspector');
  panel.classList.remove('empty');

  // Build connections list
  const connections = Object.keys(entity.connections || {});
  const inbound = [];
  graphData.links.forEach(l => {
    const src = l.source.id || l.source;
    const tgt = l.target.id || l.target;
    if (tgt === d.id && !connections.includes(src)) inbound.push(src);
  });

  // Get flows for this entity
  const entityFlows = insightsData.flows_by_entity[d.id] || {};
  const entityDocs = insightsData.docs_mentioning[d.id] || {};

  // Get hop distance
  const hop = analysisData.hop_distance.from_epstein;
  let hopDist = 'unknown';
  if (hop.wave_0.includes(d.id)) hopDist = '0 (self)';
  else if (hop.wave_1.includes(d.id)) hopDist = '1';
  else if (hop.wave_2.includes(d.id)) hopDist = '2';
  else if (hop.wave_3.includes(d.id)) hopDist = '3';
  else if (hop.wave_4.includes(d.id)) hopDist = '4';

  // Check sole connector status
  const soleConn = analysisData.sole_connectors.by_entity.find(e => e.entity === d.id);
  const networkxNode = networkxData?.nodes?.[d.id];
  const extIds = entity.external_ids || {};
  const listed = c => graphData._nodeMap[c] && shown(c);
  const hiddenConns = [...connections, ...inbound].filter(c => graphData._nodeMap[c] && !shown(c)).length;

  panel.innerHTML = `
    <div class="entity-name">${esc(d.name)}</div>
    <div class="entity-id">${esc(d.id)} · <a href="entity/${encodeURIComponent(d.id)}.html" style="font-size:11px" title="A plain page for this entity, with an address you can cite">page</a>${extIds.wikidata ? ` · <a href="https://www.wikidata.org/wiki/${esc(extIds.wikidata)}" target="_blank" style="color:#6ea8fe;font-size:11px">${esc(extIds.wikidata)}</a>` : ''}</div>
    ${isUndoc(d) ? `<div class="undoc-panel-note"><span class="undoc-swatch"></span>No registered document yet${!showUndocumented ? ' (hidden by "Show undocumented")' : ''}</div>` : ''}

    <div class="inspector-section">
      <h3>Known</h3>
      <div class="field"><span class="field-label">Cluster</span><span class="field-value"><span class="badge badge-cluster cluster-${esc(d.cluster)}">${esc(d.cluster)}</span></span></div>
      <div class="field"><span class="field-label">Types</span><span class="field-value">${d.types.map(t => `<span class="badge badge-type">${esc(t)}</span>`).join('')}</span></div>
      ${d.role ? `<div class="field"><span class="field-label">Role</span><span class="field-value">${esc(d.role)}</span></div>` : ''}
      ${d.notes ? `<div class="field"><span class="field-label">Notes</span><span class="field-value">${esc(d.notes)}</span></div>` : ''}
      <div class="field"><span class="field-label">Corpus mentions</span><span class="field-value">${fmtMentions(d.mention_count)}</span></div>
      <div class="field"><span class="field-label">Hops from Epstein</span><span class="field-value">${hopDist}</span></div>
      <div class="field"><span class="field-label" title="Share of this entity's listed links that the other entity also lists. A data-entry measure.">Listed both ways</span><span class="field-value">${Math.round(d.reciprocity_pct)}%</span></div>
      <div class="field"><span class="field-label">Bridges</span><span class="field-value">${d.bridge_count > 0 ? d.bridge_clusters.map(c => `<span class="badge badge-bridge">${c}</span>`).join('') : 'none'}</span></div>
      ${soleConn ? `<div class="field"><span class="field-label">Sole bridge</span><span class="field-value">${soleConn.sole_bridge_pairs.map(p => `<span class="badge badge-bridge">${p}</span>`).join('')}</span></div>` : ''}
      <div class="field"><span class="field-label">Clustering</span><span class="field-value" style="color:${d.clustering_coeff === 0 ? '#f0ad4e' : '#c8c8d0'}">${Math.round(d.clustering_coeff)}%${d.clustering_coeff === 0 && (d.degree) >= 2 ? ' (structural hole)' : ''}</span></div>
      <div class="field"><span class="field-label">Cluster affinity</span><span class="field-value" style="color:${d.cluster_affinity < 30 ? '#f0ad4e' : '#c8c8d0'}">${Math.round(d.cluster_affinity)}% in-cluster</span></div>

      <div class="field" style="margin-top:8px"><span class="field-label">Connections</span><span class="field-value">${d.degree}${hiddenConns ? ` <span class="undoc-note">(${hiddenConns} undocumented hidden)</span>` : ''}</span></div>
      <ul class="conn-list">
        ${connections.filter(listed).map(c => {
          const target = graphData._nodeMap[c];
          const bidir = target && Object.keys(entitiesData[c]?.connections || {}).includes(d.id);
          const cd = entity.connection_details?.[c];
          const confBadge = cd ? `<span class="badge" style="font-size:9px;margin-left:3px;color:${cd.confidence==='high'?'#4caf50':cd.confidence==='medium'?'#f0ad4e':'#f85149'}">${cd.confidence}</span>` : '';
          const relBadge = cd?.rel_type ? `<span class="badge" style="font-size:9px;margin-left:2px;color:#888">${cd.rel_type}</span>` : '';
          return `<li class="${bidir ? 'bidir' : 'unidir-out'}" onclick="selectNode(graphData._nodeMap['${esc(c)}'])">${esc(entitiesData[c]?.name || c)} <span class="badge badge-cluster cluster-${target?.cluster}">${target?.cluster}</span>${confBadge}${relBadge}${cd?.notes ? `<div style="font-size:10px;color:#666;margin-top:1px">${esc(cd.notes)}</div>` : ''}</li>`;
        }).join('')}
        ${inbound.filter(listed).map(c => {
          const src = graphData._nodeMap[c];
          return `<li class="unidir-in" onclick="selectNode(graphData._nodeMap['${esc(c)}'])">${esc(entitiesData[c]?.name || c)} <span class="badge badge-cluster cluster-${src?.cluster}">${src?.cluster}</span></li>`;
        }).join('')}
      </ul>

      ${Object.keys(entityFlows).length ? `
        <div class="field" style="margin-top:8px"><span class="field-label">Flows</span></div>
        ${Object.entries(entityFlows).map(([fname, f]) =>
          {
            const other = esc(entitiesData[f.other]?.name || f.other), amount = esc(f.amount), type = esc(f.flow_type);
            // paid_to: the flow went to a class, a fund or a regulator, and this
            // entity (when it is the destination) only stands in for it.
            const text = f.role === 'source'
              ? `${amount} to ${f.paid_to ? esc(f.paid_to) : other} (${type})`
              : f.paid_to
                ? `${amount} from ${other} to ${esc(f.paid_to)} (${type}). <span style="color:#888">Not paid to this entity; recorded here as a stand-in.</span>`
                : `${amount} from ${other} (${type})`;
            const mark = f.role === 'source' ? '→' : f.paid_to ? '·' : '←';
            return `<div class="field"><span class="field-label" style="min-width:20px">${mark}</span><span class="field-value">${text}</span></div>`;
          }
        ).join('')}
      ` : ''}

      ${Object.keys(entityDocs).length ? `
        <div class="field" style="margin-top:8px"><span class="field-label">Documents</span></div>
        ${Object.keys(entityDocs).map(doc =>
          `<div class="field"><span class="field-label" style="min-width:20px"></span><span class="field-value">${doc}</span></div>`
        ).join('')}
      ` : ''}

      ${Object.keys(entity.evidence || {}).length ? `
        <div class="field" style="margin-top:8px"><span class="field-label">Evidence</span></div>
        ${Object.keys(entity.evidence).map(e =>
          `<div class="field"><span class="field-label" style="min-width:20px"></span><span class="field-value">${e}</span></div>`
        ).join('')}
      ` : ''}
    </div>

    ${d.gap_count > 0 ? `
    <div class="inspector-section missing">
      <h3>Missing (${d.gap_count} gaps)</h3>
      ${d.gap_categories.map(g => `<div class="field"><span class="gap-pill gap-${g}">${g.replace(/_/g, ' ')}</span></div>`).join('')}
      ${d.is_orphan ? '<div class="field"><span class="field-value" style="color:#f0ad4e">No entity connects TO this node</span></div>' : ''}
      ${d.unidirectional_out > 0 ? `<div class="field"><span class="field-value" style="color:#f0ad4e">${d.unidirectional_out} connections not reciprocated</span></div>` : ''}
    </div>
    ` : ''}

    <div class="inspector-section">
      <h3>Network Metrics</h3>
      ${networkxNode ? `
        <div class="field"><span class="field-label">Betweenness</span><span class="field-value">${(networkxNode.betweenness * 100).toFixed(1)}%</span></div>
        ${networkxNode.betweenness_rank ? `<div class="field"><span class="field-label" title="Betweenness with the hub removed. The range is where the rank falls when 10% of links are dropped at random, 200 times.">Rank, hub removed</span><span class="field-value">${networkxNode.betweenness_rank} <span style="color:#888">(range ${networkxNode.betweenness_rank_lo}–${networkxNode.betweenness_rank_hi})</span></span></div>` : ''}
        <div class="field"><span class="field-label">PageRank</span><span class="field-value">${(networkxNode.pagerank * 100).toFixed(1)}%</span></div>
        <div class="field"><span class="field-label">Eigenvector</span><span class="field-value">${(networkxNode.eigenvector * 100).toFixed(1)}%</span></div>
        <div class="field"><span class="field-label">K-core</span><span class="field-value">${networkxNode.coreness}</span></div>
        <div class="field"><span class="field-label">Community</span><span class="field-value">${networkxNode.community >= 0 ? 'Community ' + networkxNode.community : 'none (the hub, or linked only to it)'}</span></div>
      ` : '<div class="field"><span class="field-value" style="color:#666">No network data</span></div>'}
    </div>


    ${(() => {
      const wd = enrichedData[d.id];
      if (!wd || !wd.properties || Object.keys(wd.properties).length === 0) return '';
      const p = wd.properties;
      const show = ['employer','educated_at','member_of','position_held','convicted_of','pseudonym','occupation','residence','founded_by','owned_by','headquarters','ceo','industry'];
      const labels = {employer:'Employer',educated_at:'Education',member_of:'Member of',position_held:'Position',convicted_of:'Convicted',pseudonym:'Pseudonym',occupation:'Occupation',residence:'Residence',founded_by:'Founded by',owned_by:'Owned by',headquarters:'HQ',ceo:'CEO',industry:'Industry'};
      const rows = show.filter(k => p[k]).map(k =>
        `<div class="field"><span class="field-label">${labels[k]||k}</span><span class="field-value">${p[k].map(v => esc(v.replace(/ \(Q\d+\)$/,''))).join(', ')}</span></div>`
      ).join('');
      const extIds = ['imdb','loc_authority','viaf','isni','gnd'].filter(k => p[k]);
      const extRow = extIds.length ? `<div class="field" style="margin-top:4px"><span class="field-label">External IDs</span><span class="field-value" style="font-size:10px">${extIds.map(k => esc(k)+':'+esc(p[k][0])).join(' · ')}</span></div>` : '';
      return `<div class="inspector-section"><h3>Wikidata</h3>${rows}${extRow}</div>`;
    })()}

    ${(() => {
      // Filed totals per tax year from the IRS's own e-filed returns
      // (data/irs990_summary.json, SRC-025). The EIN comes from the entity
      // (external_ids.ein, SRC-025); the link goes to ProPublica Nonprofit
      // Explorer, whose 990 figures are not republished here (SRC-024).
      const s = ((irs990Data && irs990Data.foundations) || {})[d.id];
      const ein = extIds.ein || (s && s.ein);
      if (!ein) return '';
      const usd = v => (v === null || v === undefined) ? '—' : '$' + Number(v).toLocaleString('en-US');
      const name = id => esc((graphData._nodeMap[id] && graphData._nodeMap[id].name) || id);
      const filings = (s && Array.isArray(s.filings)) ? [...s.filings].sort((a, b) => b.tax_year - a.tax_year) : [];
      const rows = filings.map(f => `
        <div class="field" style="flex-direction:column;align-items:flex-start;margin-top:4px">
          <span class="field-label">TY${esc(String(f.tax_year))} · Form ${esc(f.form)} · <span style="font-size:10px">${esc(f.document_id)}</span></span>
          <span class="field-value" style="font-size:11px">Revenue ${usd(f.revenue)} · Expenses ${usd(f.expenses)} · Assets ${usd(f.assets_eoy)}${f.grants_paid !== null && f.grants_paid !== undefined ? ' · Grants paid ' + usd(f.grants_paid) : ''}</span>
          ${(f.grants || []).map(g => `<span class="field-value" style="font-size:11px">Grant to ${name(g.recipient)}: ${usd(g.amount)}</span>`).join('')}
        </div>`).join('');
      const credit = filings.length ? `<div class="field"><span class="field-value" style="font-size:10px;color:#888">Source: <a href="https://www.irs.gov/charities-non-profits/form-990-series-downloads" target="_blank" rel="noopener">IRS Form 990 Series Downloads</a> (Internal Revenue Service), e-filed returns · <a href="data/irs990_summary.json" target="_blank">irs990_summary.json</a></span></div>` : '';
      return `<div class="inspector-section"><h3>IRS Form 990</h3>
        <div class="field"><span class="field-label">EIN</span><span class="field-value">${esc(ein)}</span></div>
        ${rows}${credit}
        <div class="field"><span class="field-value"><a href="https://projects.propublica.org/nonprofits/organizations/${esc(ein)}" target="_blank" rel="noopener">${esc(ein)} on ProPublica Nonprofit Explorer</a></span></div>
      </div>`;
    })()}

    <div class="inspector-section leads">
      <h3>Leads</h3>
      ${d.mention_count >= 1000 && !d.has_evidence ? `<div class="field" style="background:#2a1a0a;border:1px solid #f0ad4e44;border-radius:3px;padding:6px 8px;margin-bottom:6px"><span class="field-value" style="color:#f0ad4e;font-weight:bold">${d.mention_count.toLocaleString()} corpus mentions with zero linked evidence — top investigative priority</span></div>` : ''}
      ${d.mention_count > 0 && !d.has_evidence ? `<div class="field"><span class="field-value"><a href="https://analytics.dugganusa.com/api/v1/search?q=${encodeURIComponent(d.name)}&indexes=epstein_files" target="_blank">Search API: ${d.mention_count} hits available</a></span></div>` : ''}
      ${d.mention_count === 0 ? '<div class="field"><span class="field-value" style="color:#666">Zero corpus presence — may not appear in DOJ documents</span></div>' : ''}
      ${!d.has_evidence ? '<div class="field"><span class="field-value" style="color:#f85149">Needs evidence: find document IDs from DOJ releases, court filings, or depositions</span></div>' : ''}
    </div>

    <div class="inspector-section">
      <h3>DugganUSA Search <span id="duggan-status" style="font-size:10px;color:#666;font-weight:normal"></span></h3>
      <div id="duggan-results" style="max-height:200px;overflow-y:auto"></div>
    </div>
  `;

  // DugganUSA search runs only when asked: it sends the entity name to a third party.
  const dr = document.getElementById('duggan-results');
  if (_dugganCache[d.id]) fetchDugganResults(d.name, d.id);
  else if (dr) {
    dr.innerHTML = '<button class="dash-filter" id="duggan-go">Search DugganUSA</button><div style="color:#666;font-size:10px;margin-top:4px">Sends this name to analytics.dugganusa.com</div>';
    document.getElementById('duggan-go').addEventListener('click', () => fetchDugganResults(d.name, d.id));
  }
}

// ═══════════════════════════════════════════════════════════════
// DUGGANUSA LIVE SEARCH
// ═══════════════════════════════════════════════════════════════

const _dugganCache = {};
async function fetchDugganResults(name, entityId) {
  const status = document.getElementById('duggan-status');
  const results = document.getElementById('duggan-results');
  if (!status || !results) return;

  // Check cache
  if (_dugganCache[entityId]) {
    renderDugganResults(results, _dugganCache[entityId]);
    status.textContent = '(cached)';
    return;
  }

  status.textContent = '(loading...)';
  results.innerHTML = '<div style="color:#666;font-size:11px">Searching corpus...</div>';

  try {
    const url = `https://analytics.dugganusa.com/api/v1/search?q=${encodeURIComponent(name)}&indexes=epstein_files`;
    const resp = await fetch(url);
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const data = await resp.json();
    _dugganCache[entityId] = data;
    status.textContent = '';
    renderDugganResults(results, data);
  } catch (err) {
    status.textContent = '(error)';
    results.innerHTML = `<div style="color:#f85149;font-size:11px">${esc(err.message)}</div>`;
  }
}

function renderDugganResults(container, data) {
  const hits = data.hits || data.results || [];
  if (!hits.length) {
    container.innerHTML = '<div style="color:#666;font-size:11px">No documents found in corpus.</div>';
    return;
  }

  const total = data.total || data.estimatedTotalHits || hits.length;
  const items = hits.slice(0, 10).map(h => {
    const title = h.title || h.document_title || h.id || 'Untitled';
    const snippet = h.snippet || h._formatted?.content?.slice(0, 150) || '';
    return `<div style="margin-bottom:6px;padding:4px 0;border-bottom:1px solid #1a1a2a">
      <div style="color:#6ea8fe;font-size:11px;font-weight:500">${esc(title)}</div>
      ${snippet ? `<div style="color:#888;font-size:10px;margin-top:2px">${esc(snippet.slice(0, 120))}...</div>` : ''}
    </div>`;
  }).join('');

  container.innerHTML = `<div style="color:#888;font-size:10px;margin-bottom:6px">${esc(Number(total).toLocaleString())} results</div>${items}`;
}

// ═══════════════════════════════════════════════════════════════
// HUB AND LINK-EVIDENCE TOGGLES
// ═══════════════════════════════════════════════════════════════

let hubHidden = false, linkEvidence = false;

// Hide the central entity and its links, and stop those links from pulling,
// so the structure it otherwise covers can settle into its own layout.
function setHubHidden(v) {
  hubHidden = v;
  const hub = networkxData?.meta?.hub;
  if (!hub || !window._graphNode) return;
  const touches = l => (l.source.id || l.source) === hub || (l.target.id || l.target) === hub;
  window._graphNode.classed('hub-hidden', d => hubHidden && d.id === hub);
  window._graphLink.classed('hub-hidden', l => hubHidden && touches(l));
  const links = window._graphLink.data(), count = {};
  links.forEach(l => { [l.source, l.target].forEach(n => { const id = n.id || n; count[id] = (count[id] || 0) + 1; }); });
  window._graphSim.force('link').strength(l => hubHidden && touches(l)
    ? 0 : 1 / Math.min(count[l.source.id || l.source], count[l.target.id || l.target]));
  // Without the hub nothing pulls the graph together; lean on the centring forces.
  window._graphSim.force('x').strength(hubHidden ? 0.14 : 0.03);
  window._graphSim.force('y').strength(hubHidden ? 0.14 : 0.03);
  window._graphSim.alpha(0.7).restart();
  const b = document.getElementById('hub-toggle');
  b.classList.toggle('active', hubHidden);
  b.textContent = hubHidden ? 'Show hub' : 'Hide hub';
}

// Colour links by whether the pair cites a registered document.
function setLinkEvidence(v) {
  linkEvidence = v;
  if (!window._graphLink) return;
  const unevidenced = new Set((reportData?.unevidenced_connections?.details || [])
    .map(d => [d.entity_a, d.entity_b].sort().join('|')));
  const cited = l => !unevidenced.has([l.source.id || l.source, l.target.id || l.target].sort().join('|'));
  window._graphLink
    .attr('stroke', l => linkEvidence ? (cited(l) ? '#4caf50' : '#f0ad4e') : (l.bidirectional ? '#3a3a5a' : '#2a2a3a'))
    .attr('stroke-opacity', l => linkEvidence ? (cited(l) ? 0.9 : 0.35) : null);
  document.getElementById('link-evidence-toggle').classList.toggle('active', linkEvidence);
  updateLegend(currentColorMode);
}

document.getElementById('hub-toggle').addEventListener('click', () => setHubHidden(!hubHidden));
document.getElementById('link-evidence-toggle').addEventListener('click', () => setLinkEvidence(!linkEvidence));
