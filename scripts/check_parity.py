#!/usr/bin/env python3
"""CUE and NetworkX agree where both describe the same thing (2026-12 sweep).

Reads the built site/data (run `just build` first) and recomputes, with
NetworkX on the undirected graph, three things the CUE model also exports:

  hop distance from the centre   analysis.json  hop_distance.from_epstein
  clustering coefficient         graph.json     nodes[].clustering_coeff (percent)
  degree                         graph.json     inbound_count + unidirectional_out

and checks that networkx.json covers exactly the nodes of graph.json. Prints
counts only; entity ids appear only for a mismatch.

    just check-parity
"""
from __future__ import annotations

import json
import pathlib
import sys

DATA = pathlib.Path(__file__).resolve().parent.parent / "site" / "data"
CENTRE = "epstein"
TOLERANCE = 0.5  # percentage points, for rounding in the CUE export


def compare(graph: dict, analysis: dict, nxj: dict) -> list[str]:
    import networkx as nx
    nodes = {n["id"]: n for n in graph["nodes"]}
    g = nx.Graph()
    g.add_nodes_from(nodes)
    g.add_edges_from((l["source"], l["target"]) for l in graph["links"])
    bad: list[str] = []

    hops = nx.single_source_shortest_path_length(g, CENTRE) if CENTRE in g else {}
    waves = analysis["hop_distance"]["from_epstein"]
    cue_hops = {}
    for k, ids in waves.items():
        if k.startswith("wave_"):
            for i in ids:
                cue_hops[i] = int(k[5:])
    for i in nodes:
        if cue_hops.get(i) != hops.get(i) and not (i not in cue_hops and hops.get(i, 99) > 4):
            bad.append(f"hop distance {i}: cue={cue_hops.get(i)} networkx={hops.get(i)}")

    cc = nx.clustering(g)
    for i, n in nodes.items():
        if abs(n["clustering_coeff"] - cc[i] * 100) > TOLERANCE:
            bad.append(f"clustering {i}: cue={n['clustering_coeff']} networkx={cc[i] * 100:.2f}")
        deg = n["inbound_count"] + n["unidirectional_out"]
        if deg != g.degree(i):
            bad.append(f"degree {i}: cue={deg} networkx={g.degree(i)}")

    if set(nxj.get("nodes", {})) != set(nodes):
        bad.append(f"networkx.json nodes differ from graph.json: "
                   f"{len(set(nxj.get('nodes', {})) ^ set(nodes))} ids on one side only")
    if nxj.get("meta", {}).get("edges") != g.number_of_edges():
        bad.append(f"networkx.json edges={nxj.get('meta', {}).get('edges')} graph={g.number_of_edges()}")
    return bad


def main(data: pathlib.Path = DATA) -> int:
    try:
        graph, analysis, nxj = (json.loads((data / f"{n}.json").read_text())
                                for n in ("graph", "analysis", "networkx"))
    except FileNotFoundError as e:
        print(f"check-parity: {e.filename} missing; run `just build`", file=sys.stderr)
        return 1
    bad = compare(graph, analysis, nxj)
    for b in bad:
        print(f"  {b}", file=sys.stderr)
    print(f"check-parity: {len(graph['nodes'])} entities, 3 measures; {len(bad)} mismatch(es)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
