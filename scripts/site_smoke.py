#!/usr/bin/env python3
"""Browser smoke test of the built site (ticket 83).

Serves site/ on a free local port, opens index.html and compare.html in
headless Chromium (Playwright, in the shared venv), selects one entity of each
@type in the inspector, opens every view and checks that it drew something,
checks keyboard access to the table rows and the graph nodes, checks that a view and an entity can
be linked through the URL hash, and fails
on any page error, console error, or request to another host. Needs
`just build` first (site/data).

    just site-smoke

Prints counts and entity ids only.
"""
from __future__ import annotations

import functools
import http.server
import pathlib
import sys
import threading

SITE = pathlib.Path(__file__).resolve().parent.parent / "site"


class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass


def serve(root):
    handler = functools.partial(Quiet, directory=str(root))
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv


def main(site=SITE) -> int:
    try:
        from playwright.sync_api import sync_playwright
    except ImportError:
        print("site-smoke: playwright is not in this venv; run `just venv-link` "
              "(the shared venv installs it)", file=sys.stderr)
        return 1
    if not (site / "data" / "graph.json").exists():
        print("site-smoke: site/data/graph.json missing; run `just build`", file=sys.stderr)
        return 1
    srv = serve(site)
    try:
        return _run(sync_playwright, srv)
    finally:
        srv.shutdown()


def _run(sync_playwright, srv) -> int:
    base = f"http://127.0.0.1:{srv.server_address[1]}"
    errors = []
    with sync_playwright() as p:
        try:
            browser = p.chromium.launch()
        except Exception as e:   # missing browser or system libraries
            first = str(e).splitlines()[0]
            hint = ("install the system's libnss3 (sudo apt-get install libnss3)"
                    if "libnss" in str(e) or "libnspr" in str(e)
                    else "run `.venv/bin/python3 -m playwright install --only-shell chromium`")
            print(f"site-smoke: Chromium did not start ({first}); {hint}", file=sys.stderr)
            return 1
        page = browser.new_page()
        # The site is self-contained: libraries are in site/vendor, and the only
        # outside call (DugganUSA search) runs on a button press.
        page.on("request", lambda r: r.url.startswith(("http://", "https://"))
                and not r.url.startswith(base) and errors.append(f"outside request: {r.url}"))
        page.on("pageerror", lambda e: errors.append(f"pageerror: {e}"))
        page.on("console", lambda m: m.type == "error" and errors.append(f"console: {m.text}"))
        page.goto(f"{base}/index.html")
        page.wait_for_function("typeof graphData !== 'undefined' && graphData && graphData.nodes && window._graphNode", timeout=30000)
        picked = page.evaluate("""() => {
            const seen = {}, out = [];
            for (const n of graphData.nodes) {
              for (const t of (n.types || [])) if (!seen[t]) { seen[t] = n.id; }
            }
            for (const [t, id] of Object.entries(seen)) {
              const n = graphData.nodes.find(x => x.id === id);
              try { selectNode(n); out.push(t + ':' + id); }
              catch (e) { out.push('ERROR ' + t + ':' + id + ' ' + e.message); }
            }
            return out;
        }""")
        bad = [x for x in picked if x.startswith("ERROR")]
        errors += bad
        # A foundation with an IRS EIN shows its 990 panel (tickets 67, 85).
        ein = page.evaluate("""() => {
            const f = graphData.nodes.find(n => (n.types || []).includes('Foundation')
                && ((entitiesData[n.id] || {}).external_ids || {}).ein);
            if (!f) return 'no foundation with an EIN';
            selectNode(f);
            return [...document.querySelectorAll('.inspector-section h3')]
                .some(h => h.textContent.includes('Form 990')) ? '' : f.id + ': no Form 990 panel';
        }""")
        if ein:
            errors.append(ein)
        # Every view opens and draws something.
        views = page.evaluate("[...document.querySelectorAll('nav button[data-view]')].map(b => b.dataset.view)")
        for v in views:
            page.evaluate("v => document.querySelector(`nav button[data-view=${v}]`).click()", v)
            page.wait_for_timeout(700)
            drawn = page.evaluate("""v => {
                const el = document.getElementById(v === 'graph' ? 'graph-container' : 'dashboard');
                return el.querySelectorAll('circle, rect, path, tr').length;
            }""", v)
            if not drawn:
                errors.append(f"view {v}: nothing drawn")
            if v != "graph" and f"view={v}" not in page.evaluate("location.hash"):
                errors.append(f"view {v}: not in the URL hash")
        # Keyboard: every click target in a table view can take focus, and
        # Enter on a focused row opens that entity.
        page.evaluate("document.querySelector('nav button[data-view=dashboard]').click()")
        page.wait_for_timeout(700)
        unreachable = page.evaluate("""() => [...document.querySelectorAll(
            '#dashboard [onclick], #dashboard tr.clickable, #dashboard .lead-card, #dashboard th[data-sort]')]
            .filter(e => !e.matches('button, a[href], input') && e.tabIndex < 0).length""")
        if unreachable:
            errors.append(f"keyboard: {unreachable} click targets cannot take focus")
        page.evaluate("document.querySelector('#dashboard tbody tr.clickable').focus()")
        page.keyboard.press("Enter")
        page.wait_for_timeout(500)
        if page.evaluate("currentView") != "graph" or not page.evaluate("!!selectedNode"):
            errors.append("keyboard: Enter on a table row did not open the entity")
        # Keyboard: a force-graph node takes focus, and Enter selects it.
        want = page.evaluate("""() => {
            const g = [...document.querySelectorAll('#graph-container g.node')]
                .find(el => el.tabIndex === 0 && d3.select(el).datum().id !== (selectedNode && selectedNode.id));
            if (!g) return '';
            g.focus();
            return document.activeElement === g ? d3.select(g).datum().id : '';
        }""")
        if not want:
            errors.append("keyboard: no force-graph node can take focus")
        else:
            page.keyboard.press("Enter")
            page.wait_for_timeout(300)
            if page.evaluate("selectedNode && selectedNode.id") != want:
                errors.append("keyboard: Enter on a graph node did not select it")
        # A linked view and a linked entity open as linked.
        eid = picked[0].split(":", 1)[1] if picked and not picked[0].startswith("ERROR") else ""
        page.goto(f"{base}/index.html#view=timeline")
        page.wait_for_function("typeof graphData !== 'undefined' && graphData && graphData.nodes && window._graphNode", timeout=30000)
        page.wait_for_timeout(700)
        if page.evaluate("currentView") != "timeline":
            errors.append("link to #view=timeline did not open the timeline")
        if eid:
            page.goto(f"{base}/compare.html")
            page.goto(f"{base}/index.html#entity={eid}")
            page.wait_for_function("typeof graphData !== 'undefined' && graphData && graphData.nodes && window._graphNode", timeout=30000)
            page.wait_for_timeout(700)
            if page.evaluate("selectedNode && selectedNode.id") != eid:
                errors.append(f"link to #entity={eid} did not select it")
        page.goto(f"{base}/compare.html")
        page.wait_for_timeout(2000)
        # Entity pages: built, one per entity, every one noindex.
        pages = sorted((SITE / "entity").glob("*.html")) if (SITE / "entity").is_dir() else []
        if len(pages) < 2:
            errors.append("entity pages missing; build.sh writes them")
        elif any('<meta name="robots" content="noindex">' not in p.read_text(encoding="utf-8") for p in pages):
            errors.append("an entity page is not noindex")
        else:
            page.goto(f"{base}/entity/{pages[0].name}")
            page.wait_for_timeout(300)
            if not page.evaluate("!!document.querySelector('main h1')"):
                errors.append(f"entity/{pages[0].name}: no heading")
        page.goto(f"{base}/methods.html")
        page.wait_for_timeout(500)
        if not page.evaluate("document.querySelectorAll('main h2').length"):
            errors.append("methods.html: no sections")
        browser.close()
    print(f"site-smoke: selected {len(picked) - len(bad)} entity types, opened {len(views)} views; {len(errors)} errors")
    for e in errors:
        print(f"  {e}", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
