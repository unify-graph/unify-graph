// Evidence Map view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// EVIDENCE DEPENDENCY MAP — bipartite layout: documents ↔ entities
// Shows which documents support which entities. Click a document
// to highlight all entities that depend on it. Entities with
// single-source evidence are flagged as fragile.
// ═══════════════════════════════════════════════════════════════

function renderEvidenceMap() {
  const dashboard = document.getElementById('dashboard');

  // Build doc → entity mapping from documents data
  const docEntries = Object.entries(docsData || {});
  const entityEvidence = {}; // entity_id → [doc_ids]
  const docEntities = {};    // doc_id → [entity_ids]

  docEntries.forEach(([docId, doc]) => {
    docEntities[docId] = Object.keys(doc.mentions || {});
    Object.keys(doc.mentions || {}).forEach(eid => {
      if (!entityEvidence[eid]) entityEvidence[eid] = [];
      entityEvidence[eid].push(docId);
    });
  });

  // Also check entity evidence fields
  Object.entries(entitiesData || {}).forEach(([eid, ent]) => {
    Object.keys(ent.evidence || {}).forEach(docId => {
      if (!entityEvidence[eid]) entityEvidence[eid] = [];
      if (!entityEvidence[eid].includes(docId)) entityEvidence[eid].push(docId);
      if (!docEntities[docId]) docEntities[docId] = [];
      if (!docEntities[docId].includes(eid)) docEntities[docId].push(eid);
    });
  });

  // Hidden (undocumented, switch off) entities drop out of both sides
  Object.keys(docEntities).forEach(d => { docEntities[d] = docEntities[d].filter(shown); });

  // Filter to docs and entities that have at least one link
  const activeDocs = Object.keys(docEntities).filter(d => docEntities[d].length > 0).sort();
  const activeEntities = Object.keys(entityEvidence).filter(shown).sort((a, b) => (entityEvidence[b].length - entityEvidence[a].length));

  // Stats
  const fragile = activeEntities.filter(e => entityEvidence[e].length === 1);
  const noEvidence = graphData.nodes.filter(n => !n.has_evidence && shown(n.id)).length;

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#6ea8fe">Evidence Dependency Map</h2>
    <p style="margin-bottom:4px;color:#888">Bipartite layout: documents (left) linked to entities they support (right). Click a document to see its blast radius — which entities lose evidence if it's discredited.</p>
    <p style="margin-bottom:12px;color:#666;font-size:11px">
      <span style="color:#6ea8fe;font-weight:600">${activeDocs.length}</span> documents &middot;
      <span style="color:#4caf50;font-weight:600">${activeEntities.length}</span> entities with evidence &middot;
      <span style="color:#f0ad4e;font-weight:600">${fragile.length}</span> single-source (fragile) &middot;
      <span style="color:#f85149;font-weight:600">${noEvidence}</span> no evidence at all &middot;
      ${undocNote()}
    </p>
    <div id="evidence-container" style="width:100%;height:calc(100vh - 180px);overflow:hidden"></div>
  `;

  const container = document.getElementById('evidence-container');
  requestAnimationFrame(() => _renderEvidenceMap(container, activeDocs, activeEntities, docEntities, entityEvidence));
}

function _renderEvidenceMap(container, activeDocs, activeEntities, docEntities, entityEvidence) {
  const width = Math.max(400, container.clientWidth);
  const height = Math.max(300, container.clientHeight);

  const svg = d3.select(container).append('svg')
    .attr('width', width).attr('height', height);

  const margin = {top: 30, right: 200, bottom: 30, left: 200};
  const innerW = width - margin.left - margin.right;
  const innerH = height - margin.top - margin.bottom;
  const g = svg.append('g').attr('transform', `translate(${margin.left},${margin.top})`);

  // Layout: docs on the left, entities on the right
  const docY = d3.scaleBand().domain(activeDocs).range([0, innerH]).padding(0.1);
  const entY = d3.scaleBand().domain(activeEntities).range([0, innerH]).padding(0.1);

  // Build links
  const links = [];
  activeDocs.forEach(docId => {
    (docEntities[docId] || []).forEach(eid => {
      if (activeEntities.includes(eid)) {
        links.push({doc: docId, entity: eid});
      }
    });
  });

  // Draw links
  const linkG = g.append('g');
  const linkPaths = linkG.selectAll('path').data(links).join('path')
    .attr('d', d => {
      const y0 = docY(d.doc) + docY.bandwidth() / 2;
      const y1 = entY(d.entity) + entY.bandwidth() / 2;
      const mx = innerW / 2;
      return `M0,${y0} C${mx},${y0} ${mx},${y1} ${innerW},${y1}`;
    })
    .attr('fill', 'none')
    .attr('stroke', '#2a2a3a')
    .attr('stroke-width', 1.5)
    .attr('opacity', 0.4);

  // Draw doc nodes (left)
  const docNodes = g.selectAll('.doc-node').data(activeDocs).join('g')
    .attr('class', 'doc-node')
    .attr('transform', d => `translate(0,${docY(d) + docY.bandwidth() / 2})`)
    .style('cursor', 'pointer');

  docNodes.append('circle')
    .attr('r', d => Math.max(3, Math.min(8, (docEntities[d]?.length || 1) * 2)))
    .attr('fill', '#6ea8fe');

  docNodes.append('text')
    .attr('x', -8).attr('dy', 3)
    .attr('text-anchor', 'end')
    .attr('fill', '#888').attr('font-size', '9px')
    .text(d => {
      const doc = docsData[d];
      if (!doc) return d.length > 20 ? d.slice(0, 20) + '...' : d;
      const desc = doc.description || d;
      return desc.length > 28 ? desc.slice(0, 28) + '...' : desc;
    });

  // Draw entity nodes (right)
  const entNodes = g.selectAll('.ent-node').data(activeEntities).join('g')
    .attr('class', 'ent-node')
    .attr('transform', d => `translate(${innerW},${entY(d) + entY.bandwidth() / 2})`)
    .style('cursor', 'pointer');

  entNodes.append('circle')
    .attr('r', d => Math.max(3, Math.min(8, (entityEvidence[d]?.length || 1) * 2.5)))
    .attr('fill', d => entityEvidence[d]?.length === 1 ? '#f0ad4e' : '#4caf50')
    .attr('stroke', '#c8c8d0').attr('stroke-width', d => undocId(d) ? 1.5 : 0)
    .classed('undoc-mark', undocId);

  entNodes.append('text')
    .attr('x', 8).attr('dy', 3)
    .attr('text-anchor', 'start')
    .attr('fill', d => entityEvidence[d]?.length === 1 ? '#f0ad4e' : '#888')
    .attr('font-size', '9px')
    .text(d => {
      const ent = entitiesData[d];
      const name = ent?.name || d;
      const count = entityEvidence[d]?.length || 0;
      return `${name} (${count})`;
    });

  // Interaction: click doc to highlight its blast radius
  let selectedDoc = null;
  docNodes.on('click', function(event, docId) {
    event.stopPropagation();
    selectedDoc = selectedDoc === docId ? null : docId;
    const affected = selectedDoc ? new Set(docEntities[selectedDoc] || []) : null;
    const wouldLose = selectedDoc ? new Set((docEntities[selectedDoc] || []).filter(e => entityEvidence[e]?.length === 1)) : null;

    linkPaths
      .attr('stroke', d => !selectedDoc ? '#2a2a3a' : d.doc === selectedDoc ? (wouldLose?.has(d.entity) ? '#f85149' : '#6ea8fe') : '#1a1a2a')
      .attr('opacity', d => !selectedDoc ? 0.4 : d.doc === selectedDoc ? 0.9 : 0.08)
      .attr('stroke-width', d => !selectedDoc ? 1.5 : d.doc === selectedDoc ? 2.5 : 1);

    docNodes.select('circle')
      .attr('fill', d => !selectedDoc ? '#6ea8fe' : d === selectedDoc ? '#fff' : '#333');
    docNodes.select('text')
      .attr('fill', d => !selectedDoc ? '#888' : d === selectedDoc ? '#e8e8f0' : '#444');

    entNodes.select('circle')
      .attr('fill', d => {
        if (!selectedDoc) return entityEvidence[d]?.length === 1 ? '#f0ad4e' : '#4caf50';
        if (!affected.has(d)) return '#333';
        return wouldLose.has(d) ? '#f85149' : '#4caf50';
      });
    entNodes.select('text')
      .attr('fill', d => {
        if (!selectedDoc) return entityEvidence[d]?.length === 1 ? '#f0ad4e' : '#888';
        if (!affected.has(d)) return '#444';
        return wouldLose.has(d) ? '#f85149' : '#e8e8f0';
      });
  });

  // Click entity to navigate to graph view
  entNodes.on('click', function(event, eid) {
    if (graphData._nodeMap[eid]) switchToGraphAndSelect(eid);
  });

  // Click background to deselect
  svg.on('click', () => {
    selectedDoc = null;
    linkPaths.attr('stroke', '#2a2a3a').attr('opacity', 0.4).attr('stroke-width', 1.5);
    docNodes.select('circle').attr('fill', '#6ea8fe');
    docNodes.select('text').attr('fill', '#888');
    entNodes.select('circle').attr('fill', d => entityEvidence[d]?.length === 1 ? '#f0ad4e' : '#4caf50');
    entNodes.select('text').attr('fill', d => entityEvidence[d]?.length === 1 ? '#f0ad4e' : '#888');
  });
}
