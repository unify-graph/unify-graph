// Gap Dashboard and Sole Connectors views.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// GAP DASHBOARD
// ═══════════════════════════════════════════════════════════════

function renderDashboard() {
  // Flatten all nodes with gap info into a sortable table
  const rows = graphData.nodes.filter(n => shown(n.id)).map(n => ({
    ...n,
    total_degree: n.degree,
  })).sort((a, b) => b.gap_count - a.gap_count || b.mention_count - a.mention_count);

  // Undocumented card: report.undocumented_entities (validate.cue, ADR-007).
  // Always lists every undocumented entity, whatever the switch says.
  const ud = reportData.undocumented_entities || {count: 0, no_evidence: 0, details: []};
  const total = reportData.summary.total_entities;
  const undocCard = `
    <div style="background:#12121a;border:1px dashed #888;padding:10px;border-radius:4px;margin-bottom:12px">
      <div style="color:#888;font-size:10px">UNDOCUMENTED</div>
      <div style="color:${ud.count ? '#f0ad4e' : '#4caf50'};font-size:20px;font-weight:600">${ud.count} <span style="font-size:12px;color:#888;font-weight:normal">of ${total} entities</span></div>
      <div style="color:#666;font-size:10px;margin-bottom:6px">No evidence citation resolves to a registered document (ADR-007). A gap, not an error.
        ${ud.no_evidence} cite nothing at all; ${ud.count - ud.no_evidence} cite only unregistered IDs.
        ${showUndocumented ? '' : '<strong style="color:#c8c8d0">Hidden in every view by the "Show undocumented" switch.</strong>'}</div>
      <div style="display:flex;flex-wrap:wrap;gap:4px">
        ${ud.details.map(u => `<span class="badge badge-cluster cluster-${esc(u.cluster)} undoc-badge" style="cursor:pointer" title="${esc(u.message)}" onclick="switchToGraphAndSelect('${esc(u.entity)}')">${esc(u.entity_name)} · ${u.evidence_count} cited</span>`).join('')}
      </div>
    </div>`;

  // Identify top leads: high mentions + zero evidence
  const leads = rows
    .filter(r => r.mention_count >= 100 && !r.has_evidence)
    .sort((a, b) => b.mention_count - a.mention_count)
    .slice(0, 5);

  const dashboard = document.getElementById('dashboard');
  dashboard.innerHTML = `
    ${undocCard}
    ${leads.length > 0 ? `<div class="lead-callout">
      <h3>Top Investigative Leads — high mentions, zero evidence</h3>
      ${leads.map(l => `<span class="lead-card" onclick="switchToGraphAndSelect('${esc(l.id)}')">
        <span class="lead-name">${esc(l.name)}</span>
        <span class="lead-stat">${fmtMentions(l.mention_count)} mentions</span>
        <span class="lead-ratio">0 evidence</span>
      </span>`).join('')}
    </div>` : ''}
    <div class="dash-header">
      <button class="dash-filter active" data-filter="all">All <span class="count">${rows.length}</span></button>
      <button class="dash-filter" data-filter="missing_evidence">No evidence <span class="count">${rows.filter(r => r.gap_categories.includes('missing_evidence')).length}</span></button>
      <button class="dash-filter" data-filter="orphan">Orphans <span class="count">${rows.filter(r => r.gap_categories.includes('orphan')).length}</span></button>
      <button class="dash-filter" data-filter="cluster_isolated">Cluster isolated <span class="count">${rows.filter(r => r.gap_categories.includes('cluster_isolated')).length}</span></button>
      <button class="dash-filter" data-filter="type_inconsistent">Type mismatch <span class="count">${rows.filter(r => r.gap_categories.includes('type_inconsistent')).length}</span></button>
      <button class="dash-filter" data-filter="has_evidence">Has evidence <span class="count">${rows.filter(r => r.has_evidence).length}</span></button>
      <button class="dash-filter" data-filter="undocumented">Undocumented <span class="count">${rows.filter(isUndoc).length}</span></button>
      ${undocNote()}
    </div>
    <table>
      <thead><tr>
        <th data-sort="name">Name</th>
        <th data-sort="cluster">Cluster</th>
        <th data-sort="mention_count">Mentions</th>
        <th data-sort="total_degree">Degree</th>
        <th data-sort="gap_count">Gaps</th>
        <th data-sort="bridge_count">Bridges</th>
        <th data-sort="reciprocity_pct" title="Share of listed links that the other entity also lists">Both ways%</th>
        <th>Gap Types</th>
      </tr></thead>
      <tbody id="dash-body"></tbody>
    </table>
  `;

  let currentFilter = 'all';
  let sortKey = 'gap_count';
  let sortDir = -1;

  function renderRows() {
    let filtered = rows;
    if (currentFilter === 'has_evidence') filtered = rows.filter(r => r.has_evidence);
    else if (currentFilter === 'undocumented') filtered = rows.filter(isUndoc);
    else if (currentFilter !== 'all') filtered = rows.filter(r => r.gap_categories.includes(currentFilter));
    filtered.sort((a, b) => (a[sortKey] > b[sortKey] ? 1 : -1) * sortDir);

    document.getElementById('dash-body').innerHTML = filtered.map(r => `
      <tr class="clickable ${undocRow(r.id)}" onclick="switchToGraphAndSelect('${esc(r.id)}')">
        <td><strong>${esc(r.name)}</strong>${isUndoc(r) ? ' <span class="undoc-swatch" title="No registered document yet"></span>' : ''}</td>
        <td><span class="badge badge-cluster cluster-${esc(r.cluster)}">${esc(r.cluster)}</span></td>
        <td>${fmtMentions(r.mention_count)}</td>
        <td>${r.total_degree}</td>
        <td>${r.gap_count}</td>
        <td>${r.bridge_count}</td>
        <td>${Math.round(r.reciprocity_pct)}%</td>
        <td>${r.gap_categories.map(g => `<span class="gap-pill gap-${g}">${g.replace(/_/g,' ')}</span>`).join('')}</td>
      </tr>
    `).join('');
  }

  // Filter buttons
  dashboard.querySelectorAll('.dash-filter').forEach(btn => {
    btn.addEventListener('click', () => {
      dashboard.querySelectorAll('.dash-filter').forEach(b => b.classList.remove('active'));
      btn.classList.add('active');
      currentFilter = btn.dataset.filter;
      renderRows();
    });
  });

  // Sort headers
  dashboard.querySelectorAll('th[data-sort]').forEach(th => {
    th.addEventListener('click', () => {
      if (sortKey === th.dataset.sort) sortDir *= -1;
      else { sortKey = th.dataset.sort; sortDir = -1; }
      renderRows();
    });
  });

  renderRows();
}

// Cluster badge for an entity id, dashed when undocumented; '' when hidden.
function entityBadge(id, label) {
  if (!shown(id)) return '';
  const n = graphData._nodeMap[id];
  return `<span class="badge badge-cluster cluster-${esc(n?.cluster || 'unclassified')} ${undocBadge(id)}" style="cursor:pointer" onclick="switchToGraphAndSelect('${esc(id)}')">${esc(label || entitiesData[id]?.name || id)}</span>`;
}

function switchToGraphAndSelect(id) {
  switchView('graph');
  const node = graphData._nodeMap[id];
  if (node) selectNode(node);
  // Land on the details: for keyboard users, and on narrow screens where the
  // inspector sits below the graph.
  if (node) document.getElementById('inspector').focus();
}

// ═══════════════════════════════════════════════════════════════
// BRIDGES VIEW
// ═══════════════════════════════════════════════════════════════

function renderBridges(target) {
  const dashboard = target || document.getElementById('dashboard');
  const sc = analysisData.sole_connectors;
  const byEntity = sc.by_entity.filter(e => shown(e.entity)).sort((a, b) => b.pair_count - a.pair_count);

  dashboard.innerHTML = `
    <h2 style="margin-bottom:12px;color:#f0ad4e">Sole Connectors — ${sc.count} cluster pairs depend on a single entity</h2>
    <p style="margin-bottom:16px;color:#888">Each entity listed is the only one in its cluster with a recorded direct connection to the other cluster. The clusters remain connected through other paths; removing an entity here does not split the graph. ${undocCaveat()} ${undocNote()}</p>
    <table>
      <thead><tr><th>Entity</th><th>Cluster</th><th>Bridge Pairs</th><th>#</th></tr></thead>
      <tbody>
        ${byEntity.map(e => `
          <tr class="clickable ${undocRow(e.entity)}" onclick="switchToGraphAndSelect('${esc(e.entity)}')">
            <td><strong>${esc(e.name)}</strong></td>
            <td><span class="badge badge-cluster cluster-${esc(e.cluster)}">${esc(e.cluster)}</span></td>
            <td>${e.sole_bridge_pairs.map(p => `<span class="badge badge-bridge">${p.replace('|', ' → ')}</span>`).join(' ')}</td>
            <td>${e.pair_count}</td>
          </tr>
        `).join('')}
      </tbody>
    </table>
  `;
}
