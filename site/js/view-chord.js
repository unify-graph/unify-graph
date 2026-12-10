// Cluster Map view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// CLUSTER CHORD DIAGRAM — inter-cluster connectivity + sole connectors
// Thick chords = many connections. Thin/dashed = sole connector.
// Infra analogy: network segmentation map with single points of failure.
// ═══════════════════════════════════════════════════════════════

function renderChordDiagram() {
  const dashboard = document.getElementById('dashboard');
  const sc = analysisData.sole_connectors;

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#6ea8fe">Cluster Connectivity Map</h2>
    <p style="margin-bottom:4px;color:#888">Chord thickness = number of cross-cluster connections. <span style="color:#f0ad4e">Orange dashed</span> = sole connector (only one entity of a cluster has a direct link to the other).</p>
    <p style="margin-bottom:12px;color:#666;font-size:11px">${sc.count} cluster pairs depend on a single bridge entity. Hover for details.
      ${undocCaveat()} This view draws clusters, not entities, so the switch changes nothing here;
      undocumented entities (${undocCount()}) are counted in arcs and chords. Hover an arc for its share.</p>
    <div id="chord-container" style="width:100%;height:calc(100vh - 180px);display:flex;align-items:center;justify-content:center;position:relative"></div>
  `;

  const container = document.getElementById('chord-container');
  // Defer to next frame so container has layout dimensions
  requestAnimationFrame(() => _renderChord(container));
}

function _renderChord(container) {
  const sc = analysisData.sole_connectors;
  const size = Math.max(200, Math.min(container.clientWidth, container.clientHeight) - 40);
  const outerRadius = size / 2;
  const innerRadius = outerRadius - 24;

  // Build cluster list (only clusters with entities)
  const clusterCounts = {}, clusterUndoc = {};
  graphData.nodes.forEach(n => {
    clusterCounts[n.cluster] = (clusterCounts[n.cluster] || 0) + 1;
    if (isUndoc(n)) clusterUndoc[n.cluster] = (clusterUndoc[n.cluster] || 0) + 1;
  });
  const clusters = Object.keys(clusterCounts).sort((a, b) => clusterCounts[b] - clusterCounts[a]);
  const n = clusters.length;
  const clusterIndex = {};
  clusters.forEach((c, i) => clusterIndex[c] = i);

  // Build weighted matrix from links
  const matrix = Array.from({length: n}, () => new Array(n).fill(0));
  graphData.links.forEach(l => {
    const src = l.source.id || l.source;
    const tgt = l.target.id || l.target;
    const srcCluster = graphData._nodeMap[src]?.cluster;
    const tgtCluster = graphData._nodeMap[tgt]?.cluster;
    if (srcCluster && tgtCluster && srcCluster !== tgtCluster) {
      const i = clusterIndex[srcCluster];
      const j = clusterIndex[tgtCluster];
      if (i !== undefined && j !== undefined) {
        matrix[i][j] += 1;
      }
    }
  });

  // Build sole-connector pair lookup
  const solePairs = new Set();
  if (sc && sc.pairs) {
    sc.pairs.forEach(p => {
      const parts = p.pair.split('|');
      if (parts.length === 2) {
        const key = [clusterIndex[parts[0]], clusterIndex[parts[1]]].sort().join('-');
        solePairs.add(key);
      }
    });
  }
  // Also build from by_entity data
  if (sc && sc.by_entity) {
    sc.by_entity.forEach(e => {
      e.sole_bridge_pairs.forEach(pair => {
        const parts = pair.split('|');
        if (parts.length === 2) {
          const i = clusterIndex[parts[0]];
          const j = clusterIndex[parts[1]];
          if (i !== undefined && j !== undefined) {
            solePairs.add([i, j].sort().join('-'));
          }
        }
      });
    });
  }

  // D3 chord layout
  const chord = d3.chord()
    .padAngle(0.04)
    .sortSubgroups(d3.descending);

  const chords = chord(matrix);
  const arc = d3.arc().innerRadius(innerRadius).outerRadius(outerRadius);
  const ribbon = d3.ribbon().radius(innerRadius);

  const svg = d3.select('#chord-container').append('svg')
    .attr('width', size + 80).attr('height', size + 80)
    .append('g')
    .attr('transform', `translate(${(size + 80) / 2},${(size + 80) / 2})`);

  // Tooltip
  const tip = d3.select('#chord-container').append('div')
    .attr('class', 'tooltip').style('display', 'none');

  // Arcs (cluster segments)
  svg.selectAll('path.arc')
    .data(chords.groups)
    .join('path')
    .attr('class', 'arc')
    .attr('d', arc)
    .attr('fill', d => CLUSTER_COLORS[clusters[d.index]] || '#636e72')
    .attr('stroke', '#0a0a0f')
    .attr('stroke-width', 1)
    .attr('opacity', 0.85)
    .on('mouseover', (e, d) => {
      tip.style('display', 'block')
        .style('left', (e.offsetX + 14) + 'px').style('top', (e.offsetY - 14) + 'px')
        .html(`<strong>${clusters[d.index]}</strong><br>${clusterCounts[clusters[d.index]]} entities${clusterUndoc[clusters[d.index]] ? ` (${clusterUndoc[clusters[d.index]]} undocumented)` : ''}`);
    })
    .on('mouseout', () => tip.style('display', 'none'));

  // Arc labels
  svg.selectAll('text.cluster-label')
    .data(chords.groups)
    .join('text')
    .attr('class', 'cluster-label')
    .each(function(d) {
      const angle = (d.startAngle + d.endAngle) / 2;
      const flip = angle > Math.PI;
      d3.select(this)
        .attr('transform', `rotate(${angle * 180 / Math.PI - 90}) translate(${outerRadius + 8}) ${flip ? 'rotate(180)' : ''}`)
        .attr('text-anchor', flip ? 'end' : 'start')
        .attr('fill', CLUSTER_COLORS[clusters[d.index]] || '#636e72')
        .attr('font-size', '10px')
        .text(clusters[d.index]);
    });

  // Ribbons (chords between clusters)
  svg.selectAll('path.ribbon')
    .data(chords)
    .join('path')
    .attr('class', 'ribbon')
    .attr('d', ribbon)
    .attr('fill', d => {
      const key = [d.source.index, d.target.index].sort().join('-');
      return solePairs.has(key) ? '#f0ad4e' : CLUSTER_COLORS[clusters[d.source.index]] || '#636e72';
    })
    .attr('opacity', d => {
      const key = [d.source.index, d.target.index].sort().join('-');
      return solePairs.has(key) ? 0.6 : 0.25;
    })
    .attr('stroke', d => {
      const key = [d.source.index, d.target.index].sort().join('-');
      return solePairs.has(key) ? '#f0ad4e' : 'none';
    })
    .attr('stroke-dasharray', d => {
      const key = [d.source.index, d.target.index].sort().join('-');
      return solePairs.has(key) ? '4,3' : null;
    })
    .attr('stroke-width', d => {
      const key = [d.source.index, d.target.index].sort().join('-');
      return solePairs.has(key) ? 1.5 : 0;
    })
    .on('mouseover', (e, d) => {
      const key = [d.source.index, d.target.index].sort().join('-');
      const isSole = solePairs.has(key);
      const count = matrix[d.source.index][d.target.index] + matrix[d.target.index][d.source.index];
      let bridgeEntity = '';
      if (isSole && sc && sc.by_entity) {
        const pairStr1 = clusters[d.source.index] + '|' + clusters[d.target.index];
        const pairStr2 = clusters[d.target.index] + '|' + clusters[d.source.index];
        const bridge = sc.by_entity.find(e =>
          e.sole_bridge_pairs.includes(pairStr1) || e.sole_bridge_pairs.includes(pairStr2)
        );
        if (bridge) bridgeEntity = `<br>Sole connector: <strong>${esc(bridge.name)}</strong>`;
      }
      tip.style('display', 'block')
        .style('left', (e.offsetX + 14) + 'px').style('top', (e.offsetY - 14) + 'px')
        .html(`<strong>${clusters[d.source.index]}</strong> ↔ <strong>${clusters[d.target.index]}</strong><br>
          ${count} connections${isSole ? '<br><span style="color:#f0ad4e">⚠ Sole connector — single point of failure</span>' : ''}${bridgeEntity}`);
    })
    .on('mouseout', () => tip.style('display', 'none'));
}
