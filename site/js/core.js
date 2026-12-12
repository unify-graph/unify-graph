// State, URL hash, data loading.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// DATA LOADING
// ═══════════════════════════════════════════════════════════════

const CLUSTER_COLORS = {
  core: '#ff6b6b', financial: '#4ecdc4', hedge_fund: '#45b7d1',
  paypal_mafia: '#96ceb4', crypto: '#ffeaa7', allegations: '#ff7675',
  political: '#74b9ff', cabinet: '#a29bfe', legal: '#fd79a8',
  doj: '#e17055', shell: '#636e72', academia: '#00b894',
  media: '#fdcb6e', banking: '#00cec9', victim: '#d63031',
  intelligence: '#6c5ce7', tech: '#0984e3', staff: '#b2bec3',
  family: '#e84393', unclassified: '#636e72'
};

let graphData, reportData, insightsData, analysisData, entitiesData, flowsData, docsData, networkxData, enrichedData, irs990Data;
let selectedNode = null;
let currentColorMode = 'clusters';
let currentDomainFilter = 'all';
let bottleneckScores = {};

// Domain filter: map @type tags and clusters to domains
const DOMAIN_MAP = {
  legal:     { types: ['LegalProtection','Prosecutor','LawFirm','Allegations'], clusters: ['legal','doj'] },
  financial: { types: ['FinancialEnabler','FinancialInstitution','HedgeFund','InvestmentFirm','ShellCompany','Foundation'], clusters: ['financial','hedge_fund','banking','shell'] },
  political: { types: ['Politician','GovernmentOfficial'], clusters: ['political','cabinet'] },
  core:      { types: ['CoreNetwork','Recruiter','Scheduler','Victim','Informant','Witness'], clusters: ['core','staff','victim'] },
};
function nodeDomain(d) {
  for (const [domain, {types, clusters}] of Object.entries(DOMAIN_MAP)) {
    if (d.types?.some(t => types.includes(t)) || clusters.includes(d.cluster)) return domain;
  }
  return null;
}
let maxBottleneck = 1;

// ── Undocumented entities (ADR-007) ──
// `documented` is derived in validate.cue and exported on every graph node.
// One global switch, persisted in the URL hash as #undocumented=hide
// (absent = show all, the default), applies to every view.
let showUndocumented = true;
let currentView = 'graph';
function readHashState() {
  const p = new URLSearchParams(location.hash.slice(1));
  showUndocumented = p.get('undocumented') !== 'hide';
}
// The view and the selected entity live in the hash so both can be linked:
// #view=timeline, #entity=<id> (the graph view is the default and is omitted).
const VIEWS = ['graph', 'matrix', 'dashboard', 'bridges', 'flows', 'scatter', 'chord', 'structural', 'radial', 'evidence', 'map', 'timeline', 'fec', 'corpus'];
function applyHashNav() {
  const p = new URLSearchParams(location.hash.slice(1));
  const view = VIEWS.includes(p.get('view')) ? p.get('view') : 'graph';
  const node = graphData._nodeMap[p.get('entity')];
  if (view !== currentView) switchView(view);
  if (node && view === 'graph' && (!selectedNode || selectedNode.id !== node.id)) selectNode(node);
}
function writeHashState() {
  const p = new URLSearchParams(location.hash.slice(1));
  if (showUndocumented) p.delete('undocumented'); else p.set('undocumented', 'hide');
  if (currentView === 'graph') p.delete('view'); else p.set('view', currentView);
  if (currentView === 'graph' && selectedNode) p.set('entity', selectedNode.id); else p.delete('entity');
  const h = p.toString();
  history.replaceState(null, '', location.pathname + location.search + (h ? '#' + h : ''));
}
const isUndoc = n => !!n && n.documented === false;
const undocId = id => isUndoc(graphData._nodeMap[id]);
// Is this entity visible under the current switch? Unknown ids stay visible.
const shown = id => showUndocumented || !undocId(id);
const undocRow = id => undocId(id) ? 'undoc-row' : '';
const undocBadge = id => undocId(id) ? 'undoc-badge' : '';
function undocCount() { return graphData.nodes.filter(isUndoc).length; }
function undocLabel() {
  return `undocumented (${undocCount()}${showUndocumented ? '' : ', hidden'})`;
}
function undocLegendItem() {
  return `<div class="legend-item" title="No registered document yet"><span class="undoc-swatch"></span>${undocLabel()}</div>`;
}
// One-line legend for the views that don't show the graph legend.
function undocNote() {
  return `<span class="undoc-note"><span class="undoc-swatch"></span>dashed/faded = ${undocLabel()}: no registered document yet</span>`;
}
// ADR-007: the switch filters what is drawn, never the analysis.
const UNDOC_CAVEAT = 'Counts and analysis use the full graph; the switch only hides entities.';
function undocCaveat() { return `<span class="undoc-caveat-text">${UNDOC_CAVEAT}</span>`; }
// With nothing undocumented the switch has no effect: disable it, keep its
// state (and the #undocumented=hide hash) so it works again once there is one.
function renderUndocToggle() {
  const count = undocCount();
  const box = document.getElementById('undoc-toggle');
  box.checked = showUndocumented;
  box.disabled = count === 0;
  box.parentElement.classList.toggle('disabled', count === 0);
  document.getElementById('undoc-toggle-text').textContent = `Show undocumented (${count})`;
  document.getElementById('undoc-caveat').textContent = UNDOC_CAVEAT;
}
// Keep the entity panel in step with the switch: a newly hidden selection
// closes the panel; a visible one is re-rendered (its lists drop hidden entities).
function refreshInspector() {
  if (!selectedNode) return;
  if (shown(selectedNode.id)) { selectNode(selectedNode); return; }
  selectedNode = null;
  if (window._graphNode) {
    window._graphNode.classed('selected', false);
    window._graphLink.classed('highlighted', false);
  }
  const panel = document.getElementById('inspector');
  panel.className = 'empty';
  panel.textContent = 'Click a node to inspect';
}
function applyUndocGraph() {
  if (!window._graphNode) return;
  window._graphNode.classed('undoc-hidden', d => !shown(d.id));
  window._graphLink.classed('undoc-hidden', l =>
    !shown(l.source.id || l.source) || !shown(l.target.id || l.target));
}
function setShowUndocumented(v) {
  showUndocumented = v;
  renderUndocToggle();
  writeHashState();
  applyUndocGraph();
  refreshInspector();
  filterByDomain(currentDomainFilter);  // also refreshes the graph legend
  if (currentView !== 'graph') switchView(currentView);
}

const COMMUNITY_COLORS = ['#4e79a7','#f28e2b','#e15759','#76b7b2','#59a14f','#edc948','#b07aa1','#ff9da7','#9c755f','#bab0ac','#86bcb6','#8cd17d'];

async function loadData() {
  try {
    const files = ['graph','report','insights','analysis','entities','flows','documents','networkx'];
    const results = await Promise.all(files.map(f =>
      fetch(`data/${f}.json`).then(r => {
        if (!r.ok) throw new Error(`Failed to load ${f}.json: ${r.status}`);
        return r.json();
      })
    ));
    [graphData, reportData, insightsData, analysisData, entitiesData, flowsData, docsData, networkxData] = results;

    // Load enrichment data (optional — graceful fallback)
    enrichedData = {};
    try {
      const wd = await fetch('data/wikidata_enriched.json').then(r => r.ok ? r.json() : {});
      Object.assign(enrichedData, wd);
    } catch(e) { /* enrichment data not available */ }
    irs990Data = {};
    try {
      irs990Data = await fetch('data/irs990_summary.json').then(r => r.ok ? r.json() : {});
    } catch(e) { /* IRS 990 summary not available */ }

    // Build node lookup
    graphData._nodeMap = {};
    graphData.nodes.forEach(n => graphData._nodeMap[n.id] = n);

    // Betweenness with the hub removed (NetworkX), square-root scaled for the colour mode
    Object.entries(networkxData?.nodes || {}).forEach(([id, n]) => bottleneckScores[id] = Math.sqrt(n.betweenness_no_hub || 0));
    maxBottleneck = Math.max(...Object.values(bottleneckScores), 0) || 1;

    document.getElementById('loading').remove();
    readHashState();
    renderUndocToggle();
    renderStats();
    renderDataCounts();
    renderLegend();
    renderGraph();
    applyUndocGraph();
    renderDashboard();
    applyHashNav();
  } catch (err) {
    const loading = document.getElementById('loading');
    loading.innerHTML = `<div class="error-banner">
      <strong>Failed to load data</strong><br>
      ${esc(err.message)}<br><br>
      Run <code>./build.sh</code> to generate the data files, then serve with:<br>
      <code>python3 -m http.server -d site 8080</code>
    </div>`;
  }
}

// Corpus mention counts come from a search index that reports at most 1,000
// hits per query, so exactly 1000 means "1,000 or more".
const MENTION_CAP = 1000;
function fmtMentions(n) { n = n || 0; return n === MENTION_CAP ? '1,000+' : n.toLocaleString(); }

// Minimal HTML escaping for dynamic text
function esc(s) { const d = document.createElement('div'); d.textContent = s; return d.innerHTML; }
