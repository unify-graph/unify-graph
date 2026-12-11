// Matrix view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// ADJACENCY MATRIX — one row and one column per entity, a filled
// cell where two entities are linked. Entities are grouped by
// cluster (or community), so a dense block on the diagonal is a
// group that is linked inside, and cells away from the diagonal are
// links between groups. Cell colour says whether the link cites a
// registered document.
// ═══════════════════════════════════════════════════════════════

let matrixOrder = 'cluster';
let matrixHideHub = false;

function renderMatrix() {
  const dashboard = document.getElementById('dashboard');
  const hub = networkxData?.meta?.hub;
  const nxNodes = networkxData?.nodes || {};
  const hasCommunities = Object.keys(nxNodes).length > 0;
  if (!hasCommunities) matrixOrder = 'cluster';

  const groupOf = n => matrixOrder === 'community'
    ? (nxNodes[n.id]?.community >= 0 ? 'C' + nxNodes[n.id].community : 'none')
    : n.cluster;
  const nodes = graphData.nodes.filter(n => shown(n.id) && !(matrixHideHub && n.id === hub));
  const groups = d3.groups(nodes, groupOf)
    .map(([key, ns]) => ({ key, ns: ns.sort((a, b) => b.degree - a.degree || a.name.localeCompare(b.name)) }))
    .sort((a, b) => (a.key === 'none') - (b.key === 'none') || b.ns.length - a.ns.length || a.key.localeCompare(b.key));
  const order = groups.flatMap(g => g.ns);
  const index = new Map(order.map((n, i) => [n.id, i]));
  let at = 0;
  groups.forEach(g => { g.start = at; at += g.ns.length; });

  const unevidenced = new Set((reportData?.unevidenced_connections?.details || [])
    .map(d => [d.entity_a, d.entity_b].sort().join('|')));
  const pairs = new Map();
  graphData.links.forEach(l => {
    const s = l.source.id || l.source, t = l.target.id || l.target;
    if (s === t || !index.has(s) || !index.has(t)) return;
    const key = [s, t].sort().join('|');
    pairs.set(key, { a: s, b: t, evidenced: !unevidenced.has(key) });
  });
  const cells = [...pairs.values()];
  const withDoc = cells.filter(c => c.evidenced).length;
  const inside = cells.filter(c => groupOf(graphData._nodeMap[c.a]) === groupOf(graphData._nodeMap[c.b])).length;
  const color = g => matrixOrder === 'community'
    ? (g.key === 'none' ? '#555' : COMMUNITY_COLORS[+g.key.slice(1) % COMMUNITY_COLORS.length])
    : (CLUSTER_COLORS[g.key] || '#636e72');

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#6ea8fe">Matrix</h2>
    <p style="margin-bottom:8px;color:#888">One row and one column per entity; a filled cell means the two are linked. Entities are grouped, so a block on the diagonal is a group linked inside itself and cells elsewhere are links between groups. ${undocNote()}</p>
    <div class="dash-header" style="align-items:center">
      <button class="dash-filter ${matrixOrder === 'cluster' ? 'active' : ''}" data-morder="cluster">Group by cluster</button>
      ${hasCommunities ? `<button class="dash-filter ${matrixOrder === 'community' ? 'active' : ''}" data-morder="community">Group by community</button>` : ''}
      ${hub && shown(hub) ? `<label class="undoc-toggle"><input type="checkbox" id="matrix-hub" ${matrixHideHub ? 'checked' : ''}> Hide ${esc(entitiesData[hub]?.name || hub)}</label>` : ''}
    </div>
    <p style="margin-bottom:8px;color:#666;font-size:11px">
      <span style="color:#6ea8fe;font-weight:600">${cells.length}</span> linked pairs &middot;
      <span style="color:#4caf50;font-weight:600">${withDoc}</span> cite a registered document &middot;
      <span style="color:#f0ad4e;font-weight:600">${cells.length - withDoc}</span> cite none &middot;
      <span style="color:#c8c8d0;font-weight:600">${inside}</span> inside a group, ${cells.length - inside} between groups
    </p>
    <div id="matrix-detail" style="min-height:22px;margin-bottom:6px;color:#888;font-size:12px">Point at a cell for the pair; click it to keep it here.</div>
    <div id="matrix-container" style="width:100%;overflow:auto"></div>
    <h3 style="color:#f0ad4e;margin:20px 0 8px;font-size:13px">Linked pairs citing no registered document (${cells.length - withDoc})</h3>
    <p style="color:#888;margin-bottom:8px;font-size:11px">The work queue for links: each of these is recorded with no document on the connection itself. Pairs between the best-connected entities first.</p>
    <table><thead><tr><th>Entity</th><th>Entity</th><th>Same group</th></tr></thead><tbody id="matrix-uncited"></tbody></table>
    <button class="dash-filter" id="matrix-more" style="margin-top:8px;display:none"></button>
  `;
  const uncited = cells.filter(c => !c.evidenced)
    .sort((x, y) => (graphData._nodeMap[y.a].degree + graphData._nodeMap[y.b].degree) - (graphData._nodeMap[x.a].degree + graphData._nodeMap[x.b].degree));
  let uncitedShown = 60;
  const drawUncited = () => {
    document.getElementById('matrix-uncited').innerHTML = uncited.slice(0, uncitedShown).map(c =>
      `<tr><td>${entityBadge(c.a)}</td><td>${entityBadge(c.b)}</td><td>${groupOf(graphData._nodeMap[c.a]) === groupOf(graphData._nodeMap[c.b]) ? 'yes' : ''}</td></tr>`).join('');
    const more = document.getElementById('matrix-more');
    more.style.display = uncitedShown < uncited.length ? '' : 'none';
    more.textContent = `Show all ${uncited.length}`;
  };
  document.getElementById('matrix-more').addEventListener('click', () => { uncitedShown = uncited.length; drawUncited(); });
  drawUncited();
  dashboard.querySelectorAll('[data-morder]').forEach(b => b.addEventListener('click', () => { matrixOrder = b.dataset.morder; renderMatrix(); }));
  const hubBox = document.getElementById('matrix-hub');
  if (hubBox) hubBox.addEventListener('change', () => { matrixHideHub = hubBox.checked; renderMatrix(); });

  const container = document.getElementById('matrix-container');
  const n = order.length, labelW = 124, stripe = 5;
  const room = Math.min(container.clientWidth - labelW - stripe - 4, window.innerHeight - 230);
  const cell = Math.max(3, Math.min(9, Math.floor(room / Math.max(n, 1))));
  const size = n * cell, ox = labelW + stripe + 2, oy = stripe + 2;

  const svg = d3.select(container).append('svg').attr('width', ox + size + 2).attr('height', oy + size + 2)
    .attr('role', 'img').attr('aria-label', `Adjacency matrix of ${n} entities grouped by ${matrixOrder}: ${cells.length} linked pairs, ${withDoc} citing a registered document.`);
  svg.append('rect').attr('x', ox).attr('y', oy).attr('width', size).attr('height', size).attr('fill', '#0d0d14').attr('stroke', '#2a2a3a');

  // Group blocks on the diagonal, colour stripes and labels
  const gg = svg.append('g').selectAll('g').data(groups).join('g');
  gg.append('rect').attr('x', g => ox + g.start * cell).attr('y', g => oy + g.start * cell)
    .attr('width', g => g.ns.length * cell).attr('height', g => g.ns.length * cell)
    .attr('fill', color).attr('fill-opacity', 0.10).attr('stroke', color).attr('stroke-opacity', 0.55).attr('stroke-width', 1);
  gg.append('rect').attr('x', labelW).attr('y', g => oy + g.start * cell).attr('width', stripe).attr('height', g => g.ns.length * cell).attr('fill', color);
  gg.append('rect').attr('x', g => ox + g.start * cell).attr('y', 0).attr('width', g => g.ns.length * cell).attr('height', stripe).attr('fill', color);
  gg.filter(g => g.ns.length * cell >= 9).append('text')
    .attr('x', labelW - 5).attr('y', g => oy + (g.start + g.ns.length / 2) * cell).attr('dy', '0.35em').attr('text-anchor', 'end')
    .attr('fill', color).attr('font-size', '10px').attr('font-family', 'inherit')
    .text(g => `${g.key} (${g.ns.length})`);

  // Cells: each pair twice, mirrored on the diagonal
  const detail = document.getElementById('matrix-detail');
  const describe = c => `${entityBadge(c.a)} — ${entityBadge(c.b)} <span style="color:${c.evidenced ? '#4caf50' : '#f0ad4e'}">${c.evidenced ? 'cites a registered document' : 'cites no registered document'}</span>`;
  let pinned = null;
  svg.append('g').selectAll('rect').data(cells.flatMap(c => [[c, c.a, c.b], [c, c.b, c.a]])).join('rect')
    .attr('x', d => ox + index.get(d[2]) * cell).attr('y', d => oy + index.get(d[1]) * cell)
    .attr('width', cell).attr('height', cell)
    .attr('fill', d => d[0].evidenced ? '#4caf50' : '#f0ad4e')
    .style('cursor', 'pointer')
    .on('mouseover', (e, d) => { if (!pinned) detail.innerHTML = describe(d[0]); })
    .on('click', (e, d) => { pinned = d[0]; detail.innerHTML = describe(d[0]); })
    .append('title').text(d => `${graphData._nodeMap[d[1]].name} — ${graphData._nodeMap[d[2]].name}`);
}
