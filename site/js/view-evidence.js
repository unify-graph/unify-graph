// Evidence Map view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// EVIDENCE MAP — which documents are cited for which entities
// Three tables: documents grouped by source, a filterable document
// list, and the entities that rest on a single document.
// ═══════════════════════════════════════════════════════════════

const EVIDENCE_ROWS = 100;

// Source strings name a route as well as an origin ("DOJ EFTA via ..."), so
// they are folded into a few families for the coverage table.
function sourceFamily(s) {
  s = s || '';
  if (/DugganUSA/i.test(s)) return 'DOJ EFTA via DugganUSA';
  if (/^DOJ EFTA/i.test(s)) return 'DOJ EFTA, other routes';
  if (/^FEC/i.test(s)) return 'FEC';
  if (/House Oversight/i.test(s)) return 'House Oversight';
  if (/Senate Finance/i.test(s)) return 'Senate Finance';
  if (/CourtListener|^Court /i.test(s)) return 'Court records';
  if (/^IRS/i.test(s)) return 'IRS 990';
  if (/Deutsche Bank/i.test(s)) return 'Deutsche Bank production';
  return s ? 'Other' : 'Not registered';
}

// doc → entities and entity → docs, from document mentions and entity
// evidence. Shared with the Corpus view, so the two pages count alike.
function documentCitations() {
  const entityEvidence = {}, docEntities = {};
  const link = (docId, eid) => {
    (docEntities[docId] = docEntities[docId] || new Set()).add(eid);
    (entityEvidence[eid] = entityEvidence[eid] || new Set()).add(docId);
  };
  Object.entries(docsData || {}).forEach(([docId, doc]) => Object.keys(doc.mentions || {}).forEach(eid => link(docId, eid)));
  Object.entries(entitiesData || {}).forEach(([eid, ent]) => Object.keys(ent.evidence || {}).forEach(docId => link(docId, eid)));
  return { entityEvidence, docEntities };
}

function renderEvidenceMap() {
  const dashboard = document.getElementById('dashboard');
  const { entityEvidence, docEntities } = documentCitations();

  // Hidden (undocumented, switch off) entities drop out
  const docs = Object.keys(docEntities)
    .map(id => ({ id, doc: (docsData || {})[id] || {}, entities: [...docEntities[id]].filter(shown).sort() }))
    .filter(d => d.entities.length > 0)
    .sort((a, b) => b.entities.length - a.entities.length || a.id.localeCompare(b.id));
  const entityIds = Object.keys(entityEvidence).filter(shown);
  const single = entityIds.filter(e => entityEvidence[e].size === 1)
    .sort((a, b) => (entitiesData[a]?.name || a).localeCompare(entitiesData[b]?.name || b));
  const noEvidence = graphData.nodes.filter(n => !n.has_evidence && shown(n.id)).length;

  const bySource = {};
  docs.forEach(d => {
    const s = d.doc.source || 'not registered';
    const g = bySource[s] = bySource[s] || { docs: 0, entities: new Set() };
    g.docs++; d.entities.forEach(e => g.entities.add(e));
  });
  const sources = Object.entries(bySource).sort((a, b) => b[1].docs - a[1].docs);

  // Entity by source family: how many documents of each family an entity cites
  const coverage = {}, famTotals = {};
  entityIds.forEach(eid => {
    const row = coverage[eid] = {};
    entityEvidence[eid].forEach(docId => {
      const fam = sourceFamily(((docsData || {})[docId] || {}).source);
      row[fam] = (row[fam] || 0) + 1;
      famTotals[fam] = (famTotals[fam] || 0) + 1;
    });
  });
  const families = Object.keys(famTotals).sort((a, b) => famTotals[b] - famTotals[a]);
  const famCount = eid => Object.keys(coverage[eid]).length;
  const oneFamily = entityIds.filter(e => famCount(e) === 1);
  const coverageRows = [...entityIds].sort((a, b) => famCount(a) - famCount(b) ||
    (entitiesData[a]?.name || a).localeCompare(entitiesData[b]?.name || b));

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#6ea8fe">Evidence Map</h2>
    <p style="margin-bottom:4px;color:#888">Which documents are cited for which entities. A citation records that a document mentions an entity; it says nothing about what the document shows.</p>
    <p style="margin-bottom:12px;color:#666;font-size:11px">
      <span style="color:#6ea8fe;font-weight:600">${docs.length}</span> documents &middot;
      <span style="color:#4caf50;font-weight:600">${entityIds.length}</span> entities with evidence &middot;
      <span style="color:#f0ad4e;font-weight:600">${single.length}</span> resting on one document &middot;
      <span style="color:#f85149;font-weight:600">${noEvidence}</span> with no evidence &middot;
      ${undocNote()}
    </p>

    <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">By source</h3>
    <table style="margin-bottom:20px"><thead><tr><th>Source</th><th>Documents</th><th>Entities cited</th></tr></thead><tbody>
      ${sources.map(([s, g]) => `<tr class="clickable" data-source="${esc(s)}"><td>${esc(s)}</td><td>${g.docs}</td><td>${g.entities.size}</td></tr>`).join('')}
    </tbody></table>

    <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">Documents</h3>
    <div class="dash-header" style="align-items:center">
      <input id="evidence-filter" type="search" placeholder="Filter by ID, description, type or entity" aria-label="Filter documents" style="flex:1 1 260px;background:#1a1a2a;border:1px solid #2a2a3a;color:#e8e8f0;padding:6px 8px;font-family:inherit;font-size:12px;border-radius:3px">
      <button class="dash-filter" id="evidence-clear" style="display:none"></button>
      <span id="evidence-count" style="color:#888;font-size:11px"></span>
    </div>
    <table style="margin-bottom:20px"><thead><tr><th>Document</th><th>Type</th><th>Description</th><th>Entities</th></tr></thead><tbody id="evidence-rows"></tbody></table>

    <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">Coverage by source</h3>
    <p style="color:#888;margin-bottom:8px;font-size:11px">Documents cited per entity, by where the document came from. <span style="color:#f0ad4e;font-weight:600">${oneFamily.length}</span> of ${entityIds.length} entities rest on a single source family. Fewest families first.</p>
    <div class="dash-header"><button class="dash-filter" id="coverage-one">Only entities on one source family</button></div>
    <table style="margin-bottom:20px"><thead><tr><th>Entity</th>${families.map(f => `<th style="white-space:normal;max-width:90px;font-weight:normal">${esc(f)}</th>`).join('')}</tr></thead><tbody id="coverage-rows"></tbody></table>

    <h3 style="color:#f0ad4e;margin-bottom:8px;font-size:13px">Entities resting on one document (${single.length})</h3>
    <table><thead><tr><th>Entity</th><th>Cluster</th><th>Document</th><th>Description</th></tr></thead><tbody>
      ${single.map(eid => {
        const n = graphData._nodeMap[eid] || {}, docId = [...entityEvidence[eid]][0], doc = (docsData || {})[docId] || {};
        return `<tr class="clickable ${undocRow(eid)}" onclick="switchToGraphAndSelect('${esc(eid)}')">
          <td><strong>${esc(n.name || eid)}</strong></td>
          <td><span class="badge badge-cluster cluster-${esc(n.cluster || '')}">${esc(n.cluster || '')}</span></td>
          <td>${esc(docId)}</td><td style="white-space:normal;color:#888">${esc((doc.description || '').slice(0, 140))}</td></tr>`;
      }).join('')}
    </tbody></table>
  `;

  let onlyOne = false;
  const drawCoverage = () => {
    document.getElementById('coverage-rows').innerHTML = coverageRows.filter(e => !onlyOne || famCount(e) === 1).map(eid => `
      <tr class="${undocRow(eid)}"><td>${entityBadge(eid)}</td>${families.map(f => {
        const c = coverage[eid][f] || 0;
        const a = c ? (0.18 + 0.67 * Math.min(1, Math.log(1 + c) / Math.log(21))).toFixed(2) : 0;
        return `<td style="text-align:center;background:rgba(110,168,254,${a});color:${c ? '#e8e8f0' : '#333'}">${c || '·'}</td>`;
      }).join('')}</tr>`).join('');
    document.getElementById('coverage-one').classList.toggle('active', onlyOne);
  };
  document.getElementById('coverage-one').addEventListener('click', () => { onlyOne = !onlyOne; drawCoverage(); });
  drawCoverage();

  let source = null;
  const input = document.getElementById('evidence-filter');
  const clear = document.getElementById('evidence-clear');
  const draw = () => {
    const q = input.value.trim().toLowerCase();
    const rows = docs.filter(d => (!source || (d.doc.source || 'not registered') === source) && (!q ||
      d.id.toLowerCase().includes(q) || (d.doc.description || '').toLowerCase().includes(q) ||
      (d.doc.doc_type || '').toLowerCase().includes(q) ||
      d.entities.some(e => (entitiesData[e]?.name || e).toLowerCase().includes(q))));
    document.getElementById('evidence-count').textContent =
      `showing ${Math.min(rows.length, EVIDENCE_ROWS)} of ${rows.length}, most-cited first`;
    clear.style.display = source ? '' : 'none';
    clear.textContent = source ? `Source: ${source} ✕` : '';
    document.getElementById('evidence-rows').innerHTML = rows.slice(0, EVIDENCE_ROWS).map(d => `
      <tr>
        <td>${esc(d.id)}</td>
        <td>${esc(d.doc.doc_type || '')}</td>
        <td style="white-space:normal;color:#888;min-width:220px">${esc((d.doc.description || '').slice(0, 160))}</td>
        <td style="white-space:normal">${d.entities.length}: ${d.entities.slice(0, 6).map(e => entityBadge(e)).join(' ')}${d.entities.length > 6 ? ` <span style="color:#888">+${d.entities.length - 6}</span>` : ''}</td>
      </tr>`).join('') || '<tr><td colspan="4" style="color:#888">No document matches.</td></tr>';
  };
  input.addEventListener('input', draw);
  clear.addEventListener('click', () => { source = null; draw(); });
  dashboard.querySelectorAll('tr[data-source]').forEach(tr => tr.addEventListener('click', () => {
    source = tr.dataset.source; draw();
    document.getElementById('evidence-filter').scrollIntoView({ block: 'center' });
  }));
  draw();
}
