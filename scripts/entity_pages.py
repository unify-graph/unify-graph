#!/usr/bin/env python3
"""One static page per entity, from the built site/data (run after the exports).

    python3 -I scripts/entity_pages.py

Writes site/entity/<id>.html for every entity in graph.json and
site/entity/index.html listing them. The pages need no JavaScript and give
each entity an address that can be cited.

Every page carries <meta name="robots" content="noindex">, and none is listed
in sitemap.xml: the pages are for readers who follow a link, not for search
engines. robots.txt does not block them, because a crawler has to read a page
to see its noindex.

A page shows what the inspector shows, minus free-text notes: types, cluster,
role, the entities it is linked to (and whether each link cites a registered
document), the money flows it is part of, and the documents cited for it. No
dates of birth, nationalities or notes are written.

site/entity/ is build output (.gitignore); build.sh regenerates it.
"""
from __future__ import annotations

import html
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DATA = ROOT / "site" / "data"
OUT = ROOT / "site" / "entity"
ID_RE = re.compile(r"^[a-z0-9_]+$")

CSS = """
* { margin: 0; padding: 0; box-sizing: border-box; }
body { font-family: 'SF Mono', 'Fira Code', 'Consolas', monospace; background: #0a0a0f; color: #c8c8d0; font-size: 13px; line-height: 1.6; }
a { color: #6ea8fe; }
header { padding: 8px 16px; background: #12121a; border-bottom: 1px solid #2a2a3a; display: flex; justify-content: space-between; align-items: center; gap: 8px; flex-wrap: wrap; }
header .site { font-size: 13px; font-weight: 600; color: #e8e8f0; text-decoration: none; }
header nav a { font-size: 11px; text-decoration: none; padding: 4px 10px; border: 1px solid #2a2a3a; border-radius: 3px; color: #888; }
main { max-width: 860px; margin: 0 auto; padding: 20px 16px 80px; }
h1 { font-size: 20px; color: #e8e8f0; margin-bottom: 2px; }
h2 { font-size: 11px; text-transform: uppercase; letter-spacing: 1px; color: #6ea8fe; margin: 26px 0 8px; padding-bottom: 4px; border-bottom: 1px solid #2a2a3a; }
.id { color: #888; font-size: 11px; margin-bottom: 12px; }
.caveat { border: 1px solid #3a3a5a; background: #12121a; border-radius: 4px; padding: 10px 12px; margin: 12px 0 4px; color: #c8c8d0; }
dl { display: grid; grid-template-columns: max-content 1fr; gap: 4px 14px; }
dt { color: #777; }
table { width: 100%; border-collapse: collapse; font-size: 12px; }
th { text-align: left; padding: 6px 8px; color: #888; border-bottom: 1px solid #2a2a3a; font-weight: normal; }
td { padding: 5px 8px; border-bottom: 1px solid #1a1a2a; vertical-align: top; }
.badge { display: inline-block; padding: 1px 6px; border-radius: 2px; font-size: 10px; margin: 1px; background: #1a2a1a; border: 1px solid #3a5a3a; color: #8fbc8f; }
.yes { color: #4caf50; } .no { color: #f0ad4e; } .muted { color: #888; }
.scroll { overflow-x: auto; }
ul.az { list-style: none; columns: 220px; }
ul.az li { padding: 2px 0; break-inside: avoid; }
:focus-visible { outline: 2px solid #6ea8fe; outline-offset: 1px; }
"""

CAVEAT = ("Appearing in this graph is not evidence of wrongdoing. A link records that two entities are connected "
          "in some source; a citation records that a document mentions an entity. "
          '<a href="../methods.html">Methods and limits</a>.')


def esc(v) -> str:
    return html.escape(str(v if v is not None else ""), quote=True)


def page(title: str, body: str) -> str:
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>{esc(title)} — Epstein Network, CUE Investigation Model</title>
<link rel="icon" href="../favicon.svg" type="image/svg+xml">
<style>{CSS}</style>
</head>
<body>
<header>
  <a class="site" href="../">Epstein Network — CUE Investigation Model</a>
  <nav aria-label="Pages"><a href="./">All entities</a> <a href="../methods.html">Methods</a></nav>
</header>
<main>
{body}
</main>
</body>
</html>
"""


def link(eid: str, names: dict) -> str:
    return f'<a href="{esc(eid)}.html">{esc(names.get(eid, eid))}</a>'


def entity_page(eid, node, ent, nbrs, uncited, flows, docs, nx, names, hops) -> str:
    types = "".join(f'<span class="badge">{esc(t)}</span>' for t in node.get("types", []))
    facts = [("Cluster", esc(node.get("cluster", "")))]
    if ent.get("role"):
        facts.append(("Role", esc(ent["role"])))
    facts.append(("Linked to", f'{len(nbrs)} entit{"y" if len(nbrs) == 1 else "ies"}'))
    if eid in hops:
        facts.append(("Hops from the centre", str(hops[eid])))
    n = nx.get(eid, {})
    if n.get("betweenness_rank"):
        facts.append(("Betweenness rank, hub removed",
                      f'{n["betweenness_rank"]} <span class="muted">(range {n["betweenness_rank_lo"]}–{n["betweenness_rank_hi"]})</span>'))
    facts.append(("Documented", '<span class="yes">yes</span>' if node.get("documented")
                  else '<span class="no">no registered document yet</span>'))
    wd = (ent.get("external_ids") or {}).get("wikidata")
    if wd and re.fullmatch(r"Q\d+", str(wd)):
        facts.append(("Wikidata", f'<a href="https://www.wikidata.org/wiki/{esc(wd)}" rel="noopener">{esc(wd)}</a>'))

    out = [f"<h1>{esc(node['name'])}</h1>", f'<div class="id">{esc(eid)} {types}</div>',
           f'<p class="caveat">{CAVEAT}</p>',
           "<h2>Record</h2><dl>" + "".join(f"<dt>{k}</dt><dd>{v}</dd>" for k, v in facts) + "</dl>",
           f'<p style="margin-top:12px"><a href="../#entity={esc(eid)}">Open in the graph</a></p>']

    if nbrs:
        details = ent.get("connection_details") or {}
        rows = []
        for other in sorted(nbrs, key=lambda x: names.get(x, x).lower()):
            cited = frozenset((eid, other)) not in uncited
            rel = (details.get(other) or {}).get("rel_type", "")
            rows.append(f"<tr><td>{link(other, names)}</td><td>{esc(rel)}</td>"
                        f'<td class="{"yes" if cited else "no"}">{"cites a registered document" if cited else "no document cited"}</td></tr>')
        out.append(f'<h2>Linked entities ({len(nbrs)})</h2><div class="scroll"><table><thead><tr><th>Entity</th>'
                   f"<th>Relation</th><th>Link evidence</th></tr></thead><tbody>{''.join(rows)}</tbody></table></div>")

    mine = [(fid, f) for fid, f in sorted(flows.items()) if eid in (f.get("source"), f.get("destination"))]
    if mine:
        rows = []
        for fid, f in mine:
            to = esc(f["paid_to"]) if f.get("paid_to") else link(f["destination"], names)
            if f.get("paid_to"):
                to += f' <span class="muted">(recorded under {link(f["destination"], names)})</span>'
            cites = ", ".join(esc(d) for d in (f.get("evidence") or {})) or '<span class="no">none cited</span>'
            rows.append(f"<tr><td>{link(f['source'], names)}</td><td>{to}</td><td>{esc(f.get('amount', ''))}</td>"
                        f"<td>{esc(f.get('flow_type', ''))}</td><td>{esc(f.get('date') or f.get('period') or '')}</td><td>{cites}</td></tr>")
        out.append(f'<h2>Money flows ({len(mine)})</h2><div class="scroll"><table><thead><tr><th>From</th><th>To</th>'
                   f"<th>Amount</th><th>Type</th><th>When</th><th>Documents</th></tr></thead><tbody>{''.join(rows)}</tbody></table></div>")

    cited = sorted(ent.get("evidence") or {})
    if cited:
        rows = []
        for d in cited:
            doc = docs.get(d)
            if doc:
                desc = doc.get("description") or ""
                rows.append(f"<tr><td>{esc(d)}</td><td>{esc(doc.get('doc_type', ''))}</td>"
                            f"<td>{esc(desc[:200])}{'…' if len(desc) > 200 else ''}</td><td>{esc(doc.get('source', ''))}</td></tr>")
            else:
                rows.append(f'<tr><td>{esc(d)}</td><td colspan="3" class="no">not a registered document</td></tr>')
        out.append(f'<h2>Documents cited ({len(cited)})</h2><div class="scroll"><table><thead><tr><th>Document</th>'
                   f"<th>Type</th><th>Description</th><th>Source</th></tr></thead><tbody>{''.join(rows)}</tbody></table></div>")
    else:
        out.append('<h2>Documents cited</h2><p class="no">None yet.</p>')
    return page(node["name"], "\n".join(out))


def build(data: pathlib.Path = DATA, out: pathlib.Path = OUT) -> int:
    def load(name, default=None):
        p = data / f"{name}.json"
        if not p.is_file():
            if default is None:
                sys.exit(f"entity-pages: {p} missing; run the exports first")
            return default
        return json.loads(p.read_text(encoding="utf-8"))

    graph, entities = load("graph"), load("entities")
    docs, flows = load("documents", {}), load("flows", {})
    report, analysis, nxj = load("report", {}), load("analysis", {}), load("networkx", {})
    nodes = {n["id"]: n for n in graph["nodes"]}
    bad = [i for i in nodes if not ID_RE.match(i)]
    if bad:
        sys.exit(f"entity-pages: {len(bad)} entity ids are not safe file names")
    names = {i: n["name"] for i, n in nodes.items()}
    nbrs = {i: set() for i in nodes}
    for l in graph["links"]:
        s, t = l["source"], l["target"]
        if s in nbrs and t in nbrs and s != t:
            nbrs[s].add(t)
            nbrs[t].add(s)
    uncited = {frozenset((d["entity_a"], d["entity_b"]))
               for d in (report.get("unevidenced_connections") or {}).get("details", [])}
    hops = {}
    for k, ids in ((analysis.get("hop_distance") or {}).get("from_epstein") or {}).items():
        if k.startswith("wave_") and isinstance(ids, list):
            for i in ids:
                hops[i] = int(k[5:])

    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob("*.html"):
        old.unlink()
    for eid, node in nodes.items():
        (out / f"{eid}.html").write_text(
            entity_page(eid, node, entities.get(eid, {}), nbrs[eid], uncited, flows, docs,
                        nxj.get("nodes", {}), names, hops), encoding="utf-8")
    items = "".join(f"<li>{link(i, names)} <span class=\"muted\">{esc(nodes[i].get('cluster', ''))}</span></li>"
                    for i in sorted(nodes, key=lambda x: names[x].lower()))
    (out / "index.html").write_text(page("All entities", (
        f"<h1>All entities</h1><div class=\"id\">{len(nodes)} entities, A to Z</div>"
        f'<p class="caveat">{CAVEAT}</p><h2>Entities</h2><ul class="az">{items}</ul>')), encoding="utf-8")
    print(f"entity-pages: {len(nodes)} pages and an index in {out.relative_to(ROOT) if out.is_relative_to(ROOT) else out}")
    return 0


if __name__ == "__main__":
    sys.exit(build())
