// Keyboard and screen-reader support.
// Classic script: shares one global scope with the other files in site/js,
// loaded in the order listed in index.html.

// ═══════════════════════════════════════════════════════════════
// KEYBOARD ACCESS
// The views build their markup as strings, with rows, badges and
// cards that react to a click. This file makes every one of them
// reachable with Tab and operable with Enter or Space, labels the
// drawings, and keeps pressed/current state on the buttons, without
// each view having to do it.
// ═══════════════════════════════════════════════════════════════

const A11Y_CLICKABLE = '[onclick], tr.clickable, tr[data-source], .conn-list li, .lead-card, th[data-sort]';
const A11Y_NATIVE = 'button, a[href], input, select, textarea';

function a11yDecorate(root) {
  root.querySelectorAll(A11Y_CLICKABLE).forEach(el => {
    if (el.matches(A11Y_NATIVE)) return;
    if (!el.hasAttribute('tabindex')) el.tabIndex = 0;
    // Table rows and headers keep their table role; other click targets open an entity.
    if (!el.matches('tr, th') && !el.hasAttribute('role')) el.setAttribute('role', 'link');
  });
  root.querySelectorAll('svg:not([role])').forEach(svg => {
    const title = root.querySelector('h2')?.textContent || 'Network graph';
    svg.setAttribute('role', 'img');
    svg.setAttribute('aria-label', title.trim());
  });
  root.querySelectorAll('button.dash-filter, .graph-controls button').forEach(b =>
    b.setAttribute('aria-pressed', b.classList.contains('active') ? 'true' : 'false'));
}

function a11yNav() {
  document.querySelectorAll('nav button[data-view]').forEach(b => {
    if (b.classList.contains('active')) b.setAttribute('aria-current', 'page');
    else b.removeAttribute('aria-current');
  });
}

(function () {
  const roots = ['graph-container', 'inspector', 'dashboard'].map(id => document.getElementById(id)).filter(Boolean);
  let queued = false;
  const run = () => { queued = false; roots.forEach(a11yDecorate); a11yNav(); };
  const observer = new MutationObserver(() => { if (!queued) { queued = true; requestAnimationFrame(run); } });
  roots.forEach(r => observer.observe(r, { childList: true, subtree: true, attributes: true, attributeFilter: ['class'] }));
  const nav = document.querySelector('nav');
  if (nav) observer.observe(nav, { subtree: true, attributes: true, attributeFilter: ['class'] });
  run();

  // Enter or Space activates a focused click target that is not a native control.
  document.addEventListener('keydown', e => {
    if (e.key !== 'Enter' && e.key !== ' ') return;
    const el = e.target;
    if (!(el instanceof Element) || el.matches(A11Y_NATIVE) || !el.matches(A11Y_CLICKABLE)) return;
    e.preventDefault();
    el.click();
  });

  // Enter in the search box opens the first match.
  const search = document.getElementById('search');
  if (search) search.addEventListener('keydown', e => {
    if (e.key !== 'Enter' || !graphData) return;
    const q = search.value.trim().toLowerCase();
    if (!q) return;
    const hit = graphData.nodes.find(n => shown(n.id) && n.name.toLowerCase().startsWith(q))
      || graphData.nodes.find(n => shown(n.id) && (n.name.toLowerCase().includes(q) || n.id.includes(q)));
    if (hit) switchToGraphAndSelect(hit.id);
  });
})();
