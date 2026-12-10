#!/usr/bin/env python3
"""
NetworkX-based graph analysis for unify-graph.

Computes centrality metrics, community detection, and graph statistics on the
node-link JSON format graph. Outputs the analysis to JSON.

Every measure is computed on the undirected graph. Which entity's file a link
is written in is bookkeeping, not a property of the link.

The graph is collected outward from one entity (the hub), which lies on almost
every shortest path. Betweenness is therefore also reported with the hub
removed, with a rank interval from resampling: RANK_RESAMPLES times,
RANK_DROP_FRACTION of the links are dropped at random (fixed seed) and the
ranking recomputed; the interval is the 5th to 95th percentile of the rank.
"""

import json
import random
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Tuple

import networkx as nx

# Input/output paths (relative to repo root via script location)
_SITE_DATA = Path(__file__).resolve().parent.parent / "site" / "data"
INPUT_FILE = _SITE_DATA / "graph.json"
OUTPUT_FILE = _SITE_DATA / "networkx.json"

RANK_RESAMPLES = 200
RANK_DROP_FRACTION = 0.10
RANK_SEED = 0


def load_graph_json(filepath: Path) -> Tuple[List[Dict], List[Dict]]:
    """Load node-link format JSON and return nodes and links."""
    try:
        with open(filepath, "r") as f:
            data = json.load(f)
        return data.get("nodes", []), data.get("links", [])
    except FileNotFoundError:
        print(f"Error: {filepath} not found", file=sys.stderr)
        sys.exit(1)
    except json.JSONDecodeError as e:
        print(f"Error parsing JSON: {e}", file=sys.stderr)
        sys.exit(1)


def build_graphs(
    nodes: List[Dict], links: List[Dict]
) -> Tuple[nx.DiGraph, nx.Graph]:
    """Build both directed and undirected graphs."""
    digraph = nx.DiGraph()
    undirected = nx.Graph()

    # Add nodes with their metadata
    for node in nodes:
        node_id = node.get("id")
        if node_id:
            digraph.add_node(node_id, **node)
            undirected.add_node(node_id, **node)

    # Add edges
    for link in links:
        source = link.get("source")
        target = link.get("target")
        if source and target:
            digraph.add_edge(source, target)
            undirected.add_edge(source, target)

    return digraph, undirected


def compute_betweenness_centrality(G: nx.Graph) -> Dict[str, float]:
    """Compute normalized betweenness centrality."""
    try:
        return nx.betweenness_centrality(G, normalized=True)
    except Exception as e:
        print(f"Warning: Betweenness centrality failed: {e}", file=sys.stderr)
        return {node: 0.0 for node in G.nodes()}


def compute_pagerank(G: nx.Graph, max_iter: int = 100) -> Dict[str, float]:
    """Compute PageRank on the undirected graph."""
    try:
        if len(G) == 0:
            return {}
        return nx.pagerank(G, max_iter=max_iter, tol=1e-6)
    except Exception as e:
        print(f"Warning: PageRank failed: {e}", file=sys.stderr)
        return {node: 1.0 / len(G) for node in G.nodes()} if len(G) > 0 else {}


def compute_eigenvector_centrality(
    G: nx.Graph, max_iter: int = 1000
) -> Dict[str, float]:
    """Compute eigenvector centrality with fallback on convergence failure."""
    try:
        # Try with default iteration limit
        return nx.eigenvector_centrality(G, max_iter=max_iter, tol=1e-6)
    except nx.NetworkXError as e:
        # Fallback: Use degree centrality if eigenvector fails
        print(
            f"Warning: Eigenvector centrality didn't converge, using degree centrality: {e}",
            file=sys.stderr,
        )
        return nx.degree_centrality(G)
    except Exception as e:
        print(f"Warning: Eigenvector centrality failed: {e}", file=sys.stderr)
        return {node: 0.0 for node in G.nodes()}


def compute_degree_centrality(undirected: nx.Graph) -> Dict[str, float]:
    """Degree centrality on the undirected graph."""
    return nx.degree_centrality(undirected)


def find_hub(undirected: nx.Graph) -> str:
    """The entity with the most neighbours (ties: first by id)."""
    return min(undirected.nodes, key=lambda n: (-undirected.degree(n), n))


def _ranks(scores: Dict[str, float]) -> Dict[str, int]:
    """Competition ranking, 1 = highest; equal scores share a rank."""
    ordered = sorted(scores.values(), reverse=True)
    first = {}
    for i, v in enumerate(ordered):
        first.setdefault(v, i + 1)
    return {n: first[v] for n, v in scores.items()}


def hub_removed_betweenness(
    undirected: nx.Graph, hub: str,
    resamples: int = RANK_RESAMPLES, drop: float = RANK_DROP_FRACTION, seed: int = RANK_SEED,
) -> Dict[str, Dict[str, Any]]:
    """Betweenness with the hub removed, its rank, and a rank interval.

    Returns {entity: {"betweenness_no_hub", "rank", "rank_lo", "rank_hi"}} for
    every entity but the hub. Deterministic for a given graph and seed.
    """
    g = undirected.copy()
    g.remove_node(hub)
    base = nx.betweenness_centrality(g, normalized=True)
    rank = _ranks(base)
    edges = sorted(tuple(sorted(e)) for e in g.edges)
    rng = random.Random(seed)
    seen: Dict[str, List[int]] = {n: [] for n in g.nodes}
    k = int(len(edges) * drop)
    for _ in range(resamples):
        h = g.copy()
        h.remove_edges_from(rng.sample(edges, k))
        for n, r in _ranks(nx.betweenness_centrality(h, normalized=True)).items():
            seen[n].append(r)
    out = {}
    for n in g.nodes:
        rs = sorted(seen[n]) or [rank[n]]
        out[n] = {
            "betweenness_no_hub": round(base[n], 6),
            "rank": rank[n],
            "rank_lo": rs[int(0.05 * (len(rs) - 1))],
            "rank_hi": rs[int(round(0.95 * (len(rs) - 1)))],
        }
    return out


def detect_communities(G: nx.Graph) -> List[frozenset]:
    """Detect communities using greedy modularity optimization.

    Deterministic: greedy modularity uses no random state, so the same graph
    (same node/edge insertion order, from graph.json) and networkx version give
    the same communities, largest first. scripts/check_counts.py checks the
    published community figures against this output (ticket 45); switching to
    a randomized method such as Louvain would need a fixed seed to keep
    `just check` stable.
    """
    try:
        if len(G) == 0:
            return []
        communities = list(nx.algorithms.community.greedy_modularity_communities(G))
        return communities
    except Exception as e:
        print(f"Warning: Community detection failed: {e}", file=sys.stderr)
        return []


def compute_kcore(G: nx.Graph) -> Dict[str, int]:
    """Compute k-core decomposition (coreness values)."""
    try:
        return nx.core_number(G)
    except Exception as e:
        print(f"Warning: K-core decomposition failed: {e}", file=sys.stderr)
        return {node: 0 for node in G.nodes()}


def analyze_connected_components(G: nx.Graph) -> Dict[str, Any]:
    """Analyze connected components."""
    try:
        components = list(nx.connected_components(G))
        num_components = len(components)
        largest_size = max(len(c) for c in components) if components else 0
        return {
            "connected": num_components,
            "largest_size": largest_size,
            "num_components": num_components,
        }
    except Exception as e:
        print(f"Warning: Connected components analysis failed: {e}", file=sys.stderr)
        return {"connected": 0, "largest_size": 0, "num_components": 0}


def get_top_n(scores: Dict[str, float], n: int = 20) -> List[Dict[str, Any]]:
    """Get top N entities by score."""
    sorted_items = sorted(scores.items(), key=lambda x: x[1], reverse=True)
    return [{"entity": entity, "score": round(score, 6)} for entity, score in sorted_items[:n]]


def build_output(
    nodes: List[Dict],
    undirected: nx.Graph,
    betweenness: Dict[str, float],
    pagerank: Dict[str, float],
    eigenvector: Dict[str, float],
    degree: Dict[str, float],
    coreness: Dict[str, int],
    communities: List[frozenset],
    components_info: Dict[str, Any],
    hub: str,
    no_hub: Dict[str, Dict[str, Any]],
) -> Dict[str, Any]:
    """Build comprehensive output structure."""
    # Map community membership
    community_map = {}
    for comm_idx, community in enumerate(communities):
        for node_id in community:
            community_map[node_id] = comm_idx

    # Build nodes output with all metrics
    nodes_output = {}
    for node in nodes:
        node_id = node.get("id")
        if node_id:
            nodes_output[node_id] = {
                "betweenness": round(betweenness.get(node_id, 0.0), 6),
                "pagerank": round(pagerank.get(node_id, 0.0), 6),
                "eigenvector": round(eigenvector.get(node_id, 0.0), 6),
                "community": community_map.get(node_id, -1),
                "degree_centrality": round(degree.get(node_id, 0.0), 6),
                "coreness": coreness.get(node_id, 0),
            }
            if node_id in no_hub:
                h = no_hub[node_id]
                nodes_output[node_id].update({
                    "betweenness_no_hub": h["betweenness_no_hub"],
                    "betweenness_rank": h["rank"],
                    "betweenness_rank_lo": h["rank_lo"],
                    "betweenness_rank_hi": h["rank_hi"],
                })

    # Build communities output
    communities_output = [
        {
            "id": idx,
            "members": sorted(list(community)),
            "size": len(community),
        }
        for idx, community in enumerate(communities)
    ]

    # Build output structure
    output = {
        "meta": {
            "generated": datetime.now(timezone.utc).isoformat(),
            "nodes": len(nodes),
            "edges": undirected.number_of_edges(),
            "hub": hub,
            "rank_resamples": RANK_RESAMPLES,
            "rank_drop_fraction": RANK_DROP_FRACTION,
            "rank_seed": RANK_SEED,
        },
        "nodes": nodes_output,
        "communities": communities_output,
        "components": components_info,
        "top_betweenness": get_top_n(betweenness, 20),
        "top_pagerank": get_top_n(pagerank, 20),
        "top_betweenness_no_hub": get_top_n({n: h["betweenness_no_hub"] for n, h in no_hub.items()}, 20),
    }

    return output


def compute_structural_signatures(
    undirected: nx.Graph, communities: List[frozenset],
    betweenness: Dict[str, float], coreness: Dict[str, int],
    modularity_graph: nx.Graph | None = None,
) -> Dict[str, Any]:
    """
    Compute whole-graph structural metrics.

    Each entry holds measured values only. No network type or pattern is
    inferred from them.
    """
    from scipy import stats

    result: Dict[str, Any] = {}
    n_nodes = undirected.number_of_nodes()
    n_edges = undirected.number_of_edges()
    if n_nodes < 3:
        return {"error": "Graph too small for structural analysis"}

    # ── 1. Degree distribution ──────────────────────────────────
    degrees = [d for _, d in undirected.degree()]
    result["degree_distribution"] = {
        "mean": round(sum(degrees) / len(degrees), 2),
        "max": max(degrees),
        "min": min(degrees),
        "skewness": round(float(stats.skew(degrees)), 4),
    }

    # ── 2. Assortativity ────────────────────────────────────────
    assort = nx.degree_assortativity_coefficient(undirected)
    result["assortativity"] = {
        "coefficient": round(assort, 4),
    }

    # ── 3. Transitivity / triadic closure ───────────────────────
    transitivity = nx.transitivity(undirected)
    avg_clustering = nx.average_clustering(undirected)
    result["transitivity"] = {
        "global": round(transitivity, 4),
        "avg_clustering": round(avg_clustering, 4),
    }

    # ── 4. Small-world test ─────────────────────────────────────
    if nx.is_connected(undirected):
        avg_path = nx.average_shortest_path_length(undirected)
        # Compare to random graph
        p = 2 * n_edges / (n_nodes * (n_nodes - 1))
        C_rand = p  # expected clustering for Erdos-Renyi
        import math
        L_rand = math.log(n_nodes) / math.log(max(1, n_nodes * p)) if p > 0 else float('inf')
        sigma = (avg_clustering / max(C_rand, 0.001)) / (avg_path / max(L_rand, 0.001))
        result["small_world"] = {
            "avg_path_length": round(avg_path, 4),
            "sigma": round(sigma, 4),
            "is_small_world": sigma > 1.0,
        }
    else:
        result["small_world"] = {"error": "graph not connected"}

    # ── 5. Network centralization ───────────────────────────────
    max_degree = max(degrees)
    total_degree = sum(degrees)
    centralization = max_degree / total_degree if total_degree > 0 else 0
    # Freeman centralization
    degree_centrality = nx.degree_centrality(undirected)
    max_dc = max(degree_centrality.values())
    freeman = sum(max_dc - v for v in degree_centrality.values()) / ((n_nodes - 1) * (n_nodes - 2) / (n_nodes - 1)) if n_nodes > 2 else 0
    result["centralization"] = {
        "degree_share": round(centralization, 4),
        "freeman": round(freeman, 4),
    }

    # ── 6. Broker detection (betweenness/degree ratio) ──────────
    degree_dict = dict(undirected.degree())
    broker_ratio = {}
    for node in undirected.nodes():
        d = degree_dict[node]
        b = betweenness.get(node, 0)
        broker_ratio[node] = round(b / max(d, 1) * n_nodes, 4)
    top_brokers = sorted(broker_ratio.items(), key=lambda x: x[1], reverse=True)[:10]
    result["broker_detection"] = {
        "description": "Betweenness/degree ratio — high ratio = strategic positioning with minimal exposure",
        "top_brokers": [
            {"entity": e, "ratio": r, "betweenness": round(betweenness.get(e, 0), 6), "degree": degree_dict[e]}
            for e, r in top_brokers
        ],
    }

    # ── 7. Core-periphery analysis ──────────────────────────────
    max_core = max(coreness.values()) if coreness else 0
    core_nodes = [n for n, k in coreness.items() if k == max_core]
    periphery_nodes = [n for n, k in coreness.items() if k < max_core]
    core_subgraph = undirected.subgraph(core_nodes)
    core_density = nx.density(core_subgraph) if len(core_nodes) > 1 else 0
    periphery_subgraph = undirected.subgraph(periphery_nodes)
    periphery_density = nx.density(periphery_subgraph) if len(periphery_nodes) > 1 else 0
    result["core_periphery"] = {
        "max_k_core": max_core,
        "core_size": len(core_nodes),
        "periphery_size": len(periphery_nodes),
        "core_density": round(core_density, 4),
        "periphery_density": round(periphery_density, 4),
        "core_members": sorted(core_nodes),
    }

    # ── 8. Community modularity ─────────────────────────────────
    if communities:
        community_map = {}
        for idx, comm in enumerate(communities):
            for node in comm:
                community_map[node] = idx
        partition = community_map
        # `communities` partitions modularity_graph (the graph without the hub)
        # when one is given; groups of one are not counted as communities.
        modularity = nx.algorithms.community.modularity(modularity_graph or undirected, communities)
        comm_sizes = sorted([len(c) for c in communities if len(c) >= 2], reverse=True)
        result["modularity"] = {
            "value": round(modularity, 4),
            "num_communities": len(comm_sizes),
            "sizes": comm_sizes,
        }
    else:
        result["modularity"] = {"error": "no communities detected"}

    return result


def _uniform_numbers(items):
    """GEXF/GraphML declare one type per attribute, taken from the first value
    seen; promote an attribute's ints to float when any of its values is a float
    (reciprocity_pct is 0 on some nodes and 33.3 on others; ticket 68)."""
    floaty = {k for _, d in items for k, v in d.items() if isinstance(v, float)}
    for _, d in items:
        for k in floaty:
            if isinstance(d.get(k), int) and not isinstance(d.get(k), bool):
                d[k] = float(d[k])


def export_graph_formats(undirected: nx.Graph) -> None:
    """Export GEXF and GraphML for interoperability with Gephi, Cytoscape, etc.
    A failed export raises (the build fails) instead of printing a warning."""
    # Create a clean copy with only scalar node attributes
    # (GEXF/GraphML don't support dicts or lists)
    clean = nx.Graph()
    scalar_types = (str, int, float, bool)
    nodes = [(n, {k: v for k, v in d.items() if isinstance(v, scalar_types)})
             for n, d in undirected.nodes(data=True)]
    edges = [((u, v), {k: x for k, x in d.items() if isinstance(x, scalar_types)})
             for u, v, d in undirected.edges(data=True)]
    _uniform_numbers(nodes)
    _uniform_numbers(edges)
    for node, attrs in nodes:
        clean.add_node(node, **attrs)
    for (u, v), attrs in edges:
        clean.add_edge(u, v, **attrs)

    gexf_path = _SITE_DATA / "graph.gexf"
    graphml_path = _SITE_DATA / "graph.graphml"
    nx.write_gexf(clean, str(gexf_path))
    print(f"GEXF export: {gexf_path}", file=sys.stderr)
    nx.write_graphml(clean, str(graphml_path))
    print(f"GraphML export: {graphml_path}", file=sys.stderr)


def main():
    """Main analysis pipeline."""
    print("Loading graph data...", file=sys.stderr)
    nodes, links = load_graph_json(INPUT_FILE)
    print(f"Loaded {len(nodes)} nodes and {len(links)} links", file=sys.stderr)

    print("Building NetworkX graphs...", file=sys.stderr)
    _, undirected = build_graphs(nodes, links)
    print(
        f"Undirected graph: {undirected.number_of_nodes()} nodes, {undirected.number_of_edges()} edges",
        file=sys.stderr,
    )

    print("Computing centrality metrics...", file=sys.stderr)
    betweenness = compute_betweenness_centrality(undirected)
    pagerank = compute_pagerank(undirected)
    eigenvector = compute_eigenvector_centrality(undirected)
    degree = compute_degree_centrality(undirected)

    hub = find_hub(undirected)
    print(f"Hub: {hub}; betweenness with the hub removed, {RANK_RESAMPLES} resamples...", file=sys.stderr)
    no_hub = hub_removed_betweenness(undirected, hub)

    print("Computing k-core decomposition...", file=sys.stderr)
    coreness = compute_kcore(undirected)

    # Communities are detected with the hub removed: with it in, it pulls a
    # third of the graph into one group. An entity linked only to the hub is
    # then on its own and belongs to no community (community -1), like the hub.
    print("Detecting communities (hub removed)...", file=sys.stderr)
    without_hub = undirected.copy()
    without_hub.remove_node(hub)
    partition = detect_communities(without_hub)
    communities = [c for c in partition if len(c) >= 2]
    unassigned = undirected.number_of_nodes() - sum(len(c) for c in communities)
    print(f"Found {len(communities)} communities; {unassigned} entities in none", file=sys.stderr)

    print("Analyzing connected components...", file=sys.stderr)
    components_info = analyze_connected_components(undirected)
    print(
        f"Connected components: {components_info['connected']}, largest: {components_info['largest_size']} nodes",
        file=sys.stderr,
    )

    print("Computing structural signatures...", file=sys.stderr)
    signatures = compute_structural_signatures(
        undirected, partition, betweenness, coreness, modularity_graph=without_hub,
    )

    print("Exporting graph interchange formats...", file=sys.stderr)
    export_graph_formats(undirected)

    print("Building output structure...", file=sys.stderr)
    output = build_output(
        nodes,
        undirected,
        betweenness,
        pagerank,
        eigenvector,
        degree,
        coreness,
        communities,
        components_info,
        hub,
        no_hub,
    )
    output["structural_signatures"] = signatures
    output["meta"]["communities_hub_removed"] = True
    output["meta"]["community_unassigned"] = unassigned

    print(f"Writing results to {OUTPUT_FILE}...", file=sys.stderr)
    OUTPUT_FILE.parent.mkdir(parents=True, exist_ok=True)
    with open(OUTPUT_FILE, "w") as f:
        json.dump(output, f, indent=2)

    # Print summary
    print("\n=== Analysis Summary ===", file=sys.stdout)
    print(f"Nodes: {output['meta']['nodes']}", file=sys.stdout)
    print(f"Edges: {output['meta']['edges']}", file=sys.stdout)
    print(f"Communities detected: {len(output['communities'])}", file=sys.stdout)
    print(f"Connected components: {output['components']['connected']}", file=sys.stdout)
    print(f"Largest component: {output['components']['largest_size']} nodes", file=sys.stdout)
    print(f"\nTop 5 by betweenness centrality:", file=sys.stdout)
    for item in output["top_betweenness"][:5]:
        print(f"  {item['entity']}: {item['score']}", file=sys.stdout)
    print(f"\nTop 5 by PageRank:", file=sys.stdout)
    for item in output["top_pagerank"][:5]:
        print(f"  {item['entity']}: {item['score']}", file=sys.stdout)
    print(f"\nOutput written to: {OUTPUT_FILE}", file=sys.stdout)


if __name__ == "__main__":
    main()
