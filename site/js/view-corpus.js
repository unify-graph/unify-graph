// Corpus view.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// CORPUS — the document registry itself: every registered document
// by source family (sourceFamily, view-evidence.js), doc_type and
// year (docYear and drawDocumentYears, view-timeline.js), how many
// are DugganUSA stubs nobody has reviewed, and which entities each
// cites (documentCitations, view-evidence.js). The Evidence Map
// counts only documents that cite an entity; this view lists all.
// ═══════════════════════════════════════════════════════════════

const CORPUS_ROWS = 100;
const DUGGAN_SOURCE = 'DOJ EFTA via DugganUSA';
let corpusFamily = '', corpusType = '';

function renderCorpus() {
  const dashboard = document.getElementById('dashboard');
  const { docEntities } = documentCitations();
  const docs = Object.entries(docsData || {}).map(([id, doc]) => ({
    id, doc, family: sourceFamily(doc.source), type: doc.doc_type || 'unknown', year: docYear(doc),
    stub: doc.source === DUGGAN_SOURCE,
    entities: [...(docEntities[id] || [])].filter(shown).sort(),
  }));
  const stubs = docs.filter(d => d.stub).length;
  const dated = docs.filter(d => d.year).length;
  const uncited = docs.filter(d => !(docEntities[d.id] || new Set()).size).length;

  // Source family × doc_type
  const types = d3.groups(docs, d => d.type).sort((a, b) => b[1].length - a[1].length || a[0].localeCompare(b[0])).map(g => g[0]);
  const families = d3.groups(docs, d => d.family).map(([family, ds]) => ({
    family, ds, byType: d3.rollup(ds, v => v.length, d => d.type),
    stubs: ds.filter(d => d.stub).length, entities: new Set(ds.flatMap(d => d.entities)).size,
    dated: ds.filter(d => d.year).length,
  })).sort((a, b) => b.ds.length - a.ds.length || a.family.localeCompare(b.family));
  if (!families.some(f => f.family === corpusFamily)) corpusFamily = '';
  if (!types.includes(corpusType)) corpusType = '';
  const maxCell = d3.max(families, f => d3.max([...f.byType.values()])) || 1;
  const tile = (label, value, color) => `<div style="background:#12121a;border:1px solid #2a2a3a;padding:10px;border-radius:4px"><div style="color:#888;font-size:10px">${label}</div><div style="color:${color || '#6ea8fe'};font-size:20px;font-weight:600">${value}</div></div>`;

  dashboard.innerHTML = `
    <h2 style="margin-bottom:4px;color:#6ea8fe">Corpus</h2>
    <p style="margin-bottom:4px;color:#888">Every registered document: where it came from, what kind of document it is, its year where one is recorded, and which entities it cites. A citation records that a document mentions an entity; it says nothing about what the document shows. ${undocNote()}</p>
    <p style="margin-bottom:12px;color:#666;font-size:11px">DugganUSA stubs are documents registered from a DugganUSA citation (an EFTA ID and the entities it was found for) and not yet reviewed: their text has not been read here. Whether a document's text is held in the local cache is not part of the published data, so it is not counted on this page.</p>
    <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:8px;margin-bottom:12px">
      ${tile('REGISTERED DOCUMENTS', docs.length)}
      ${tile('DUGGANUSA STUBS, NOT REVIEWED', stubs, '#f0ad4e')}
      ${tile('CARRY A DATE', dated)}
      ${tile('CITE NO ENTITY', uncited, uncited ? '#f85149' : '#4caf50')}
    </div>
    <div id="corpus-years" style="margin-bottom:14px"></div>

    <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">By source family and type</h3>
    <p style="color:#888;margin-bottom:8px;font-size:11px">Documents per source family and <code>doc_type</code>. Select a row to list its documents below.</p>
    <div style="overflow-x:auto;margin-bottom:20px"><table><thead><tr><th>Source family</th><th>Documents</th><th>DugganUSA stubs</th><th>Dated</th><th>Entities cited</th>${types.map(t => `<th style="white-space:normal;max-width:90px;font-weight:normal">${esc(t.replace(/_/g, ' '))}</th>`).join('')}</tr></thead><tbody>
      ${families.map(f => `<tr class="clickable" data-family="${esc(f.family)}">
        <td>${esc(f.family)}</td><td style="font-weight:600">${f.ds.length}</td>
        <td style="color:${f.stubs ? '#f0ad4e' : '#333'}">${f.stubs || '·'}</td><td>${f.dated}</td><td>${f.entities}</td>
        ${types.map(t => {
          const c = f.byType.get(t) || 0;
          const a = c ? (0.18 + 0.67 * Math.min(1, Math.log(1 + c) / Math.log(1 + maxCell))).toFixed(2) : 0;
          return `<td style="text-align:center;background:rgba(110,168,254,${a});color:${c ? '#e8e8f0' : '#333'}">${c || '·'}</td>`;
        }).join('')}</tr>`).join('')}
    </tbody></table></div>

    <h3 style="color:#6ea8fe;margin-bottom:8px;font-size:13px">Documents</h3>
    <div class="dash-header" style="align-items:center">
      <input id="corpus-filter" type="search" placeholder="Filter by ID, description, source or entity" aria-label="Filter documents" style="flex:1 1 240px;background:#1a1a2a;border:1px solid #2a2a3a;color:#e8e8f0;padding:6px 8px;font-family:inherit;font-size:12px;border-radius:3px">
      <select id="corpus-family" aria-label="Source family" class="dash-filter">
        <option value="">All source families</option>
        ${families.map(f => `<option value="${esc(f.family)}">${esc(f.family)}</option>`).join('')}
      </select>
      <select id="corpus-type" aria-label="Document type" class="dash-filter">
        <option value="">All types</option>
        ${types.map(t => `<option value="${esc(t)}">${esc(t.replace(/_/g, ' '))}</option>`).join('')}
      </select>
      <span id="corpus-count" style="color:#888;font-size:11px"></span>
    </div>
    <table><thead><tr><th>Document</th><th>Source</th><th>Type</th><th>Year</th><th>Description</th><th>Entities cited</th></tr></thead><tbody id="corpus-rows"></tbody></table>
  `;
  drawDocumentYears(document.getElementById('corpus-years'));

  const input = document.getElementById('corpus-filter');
  const famSel = document.getElementById('corpus-family'), typeSel = document.getElementById('corpus-type');
  famSel.value = corpusFamily; typeSel.value = corpusType;
  const sorted = [...docs].sort((a, b) => (b.year || 0) - (a.year || 0) || a.id.localeCompare(b.id));
  const draw = () => {
    corpusFamily = famSel.value; corpusType = typeSel.value;
    const q = input.value.trim().toLowerCase();
    const rows = sorted.filter(d => (!corpusFamily || d.family === corpusFamily) && (!corpusType || d.type === corpusType) && (!q ||
      d.id.toLowerCase().includes(q) || (d.doc.description || '').toLowerCase().includes(q) ||
      (d.doc.source || '').toLowerCase().includes(q) ||
      d.entities.some(e => (entitiesData[e]?.name || e).toLowerCase().includes(q))));
    document.getElementById('corpus-count').textContent =
      `showing ${Math.min(rows.length, CORPUS_ROWS)} of ${rows.length}, newest first, undated last`;
    dashboard.querySelectorAll('tr[data-family]').forEach(tr => tr.classList.toggle('active', tr.dataset.family === corpusFamily));
    document.getElementById('corpus-rows').innerHTML = rows.slice(0, CORPUS_ROWS).map(d => `
      <tr>
        <td>${esc(d.id)}${d.stub ? ' <span class="badge badge-bridge" title="Registered from a DugganUSA citation; not yet reviewed">stub</span>' : ''}</td>
        <td style="white-space:normal;color:#888;min-width:140px">${esc(d.doc.source || 'not registered')}</td>
        <td>${esc(d.type.replace(/_/g, ' '))}</td>
        <td>${d.year || ''}</td>
        <td style="white-space:normal;color:#888;min-width:220px">${esc((d.doc.description || '').slice(0, 160))}</td>
        <td style="white-space:normal">${d.entities.length}${d.entities.length ? ': ' : ''}${d.entities.slice(0, 6).map(e => entityBadge(e)).join(' ')}${d.entities.length > 6 ? ` <span style="color:#888">+${d.entities.length - 6}</span>` : ''}</td>
      </tr>`).join('') || '<tr><td colspan="6" style="color:#888">No document matches.</td></tr>';
  };
  input.addEventListener('input', draw);
  famSel.addEventListener('change', draw);
  typeSel.addEventListener('change', draw);
  dashboard.querySelectorAll('tr[data-family]').forEach(tr => tr.addEventListener('click', () => {
    famSel.value = famSel.value === tr.dataset.family ? '' : tr.dataset.family;
    draw();
    input.scrollIntoView({ block: 'center' });
  }));
  draw();
}
