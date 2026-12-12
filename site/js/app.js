// View switching, search, boot.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// VIEW SWITCHING
// ═══════════════════════════════════════════════════════════════

function switchView(view) {
  const main = document.getElementById('main');
  const graphContainer = document.getElementById('graph-container');
  const inspector = document.getElementById('inspector');
  const dashboard = document.getElementById('dashboard');
  const legend = document.getElementById('legend');
  if (view === 'bridges' || view === 'radial') {   // old links: now tabs of Structural
    structuralTab = view === 'bridges' ? 'bridges' : 'reach';
    view = 'structural';
  }
  currentView = view;

  document.querySelectorAll('nav button').forEach(b => b.classList.toggle('active', b.dataset.view === view));

  if (view === 'graph') {
    main.className = 'main graph-mode';
    graphContainer.style.display = '';
    inspector.style.display = '';
    dashboard.style.display = 'none';
    legend.style.display = '';
  } else {
    main.className = 'main dash-mode';
    graphContainer.style.display = 'none';
    inspector.style.display = 'none';
    dashboard.style.display = 'block';
    legend.style.display = 'none';
    if (view === 'dashboard') renderDashboard();
    else if (view === 'scatter') renderGapScatter();
    else if (view === 'chord') renderChordDiagram();
    else if (view === 'structural') renderStructural();
    else if (view === 'evidence') renderEvidenceMap();
    else if (view === 'map') renderMap();
    else if (view === 'timeline') renderTimeline();
    else if (view === 'flows') renderFlows();
    else if (view === 'matrix') renderMatrix();
    else if (view === 'fec') renderFec();
    else if (view === 'corpus') renderCorpus();
  }
  writeHashState();
}

document.querySelectorAll('nav button').forEach(btn => {
  btn.addEventListener('click', () => switchView(btn.dataset.view));
});

// ═══════════════════════════════════════════════════════════════
// SEARCH
// ═══════════════════════════════════════════════════════════════

document.getElementById('search').addEventListener('input', e => {
  const q = e.target.value.toLowerCase();
  if (!q) {
    window._graphNode.style('display', null);
    window._graphLink.style('display', null);
    return;
  }
  const matches = new Set(graphData.nodes.filter(n =>
    n.name.toLowerCase().includes(q) || n.id.includes(q) || n.cluster.includes(q)
  ).map(n => n.id));

  window._graphNode.style('display', n => matches.has(n.id) ? null : 'none');
  window._graphLink.style('display', l => {
    const src = l.source.id || l.source;
    const tgt = l.target.id || l.target;
    return matches.has(src) && matches.has(tgt) ? null : 'none';
  });
});

// "Show undocumented" switch (ADR-007): one global filter for every view
document.getElementById('undoc-toggle').addEventListener('change', e => {
  if (graphData) setShowUndocumented(e.target.checked);
});
window.addEventListener('hashchange', () => {
  if (!graphData) return;
  const before = showUndocumented;
  readHashState();
  if (showUndocumented !== before) setShowUndocumented(showUndocumented);
  applyHashNav();
});

// About panel toggle
document.getElementById('about-btn').addEventListener('click', () => {
  const p = document.getElementById('about-panel');
  p.style.display = p.style.display === 'none' ? 'block' : 'none';
});

// Redraw the open view when the window changes size (rotation, split screen).
// The force graph scales through its viewBox and needs no redraw.
let _resizeTimer = null, _lastWidth = window.innerWidth;
window.addEventListener('resize', () => {
  if (!graphData || window.innerWidth === _lastWidth) return;   // ignore mobile URL-bar height changes
  _lastWidth = window.innerWidth;
  clearTimeout(_resizeTimer);
  _resizeTimer = setTimeout(() => { if (currentView !== 'graph') switchView(currentView); }, 200);
});

// Boot
loadData();
