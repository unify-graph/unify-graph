#!/usr/bin/env python3
"""Browser smoke test of the built site (ticket 83).

Serves site/ on a free local port, opens index.html and compare.html in
headless Chromium (Playwright, in the shared venv), selects one entity of each
@type in the inspector, and fails on any page error or console error. Needs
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
        page.on("pageerror", lambda e: errors.append(f"pageerror: {e}"))
        page.on("console", lambda m: m.type == "error" and errors.append(f"console: {m.text}"))
        page.goto(f"{base}/index.html")
        page.wait_for_function("typeof graphData !== 'undefined' && graphData && graphData.nodes", timeout=30000)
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
        page.goto(f"{base}/compare.html")
        page.wait_for_timeout(2000)
        browser.close()
    print(f"site-smoke: selected {len(picked) - len(bad)} entity types; {len(errors)} errors")
    for e in errors:
        print(f"  {e}", file=sys.stderr)
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
