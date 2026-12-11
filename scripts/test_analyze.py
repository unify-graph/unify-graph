"""Tests for analyze.py, toon_export.py and ftm_export.py on synthetic graphs:
cd scripts && python3 -m unittest test_analyze

No site/data is read; every graph here is made up.
"""
import json
import pathlib
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import analyze  # noqa: E402
import check_parity  # noqa: E402
import ftm_export  # noqa: E402
import toon_export  # noqa: E402


def star(n=6, extra=()):
    """Hub `h` with spokes s1..sn, each link declared on both sides, plus
    one-way `extra` links."""
    nodes = [{"id": "h"}] + [{"id": f"s{i}"} for i in range(1, n + 1)]
    links = []
    for i in range(1, n + 1):
        links += [{"source": "h", "target": f"s{i}"}, {"source": f"s{i}", "target": "h"}]
    links += [{"source": a, "target": b} for a, b in extra]
    return nodes, links


class BuildGraphs(unittest.TestCase):
    def test_reciprocal_links_are_one_undirected_edge(self):
        nodes, links = star(4)
        d, u = analyze.build_graphs(nodes, links)
        self.assertEqual(d.number_of_edges(), 8)
        self.assertEqual(u.number_of_edges(), 4)
        self.assertEqual(u.number_of_nodes(), 5)

    def test_links_without_an_end_are_skipped(self):
        d, u = analyze.build_graphs([{"id": "a"}, {"id": "b"}],
                                    [{"source": "a"}, {"target": "b"}, {"source": "a", "target": "b"}])
        self.assertEqual(u.number_of_edges(), 1)


class Metrics(unittest.TestCase):
    def setUp(self):
        self.nodes, self.links = star(6, extra=[("s1", "s2"), ("s2", "s3"), ("s1", "s3")])
        self.d, self.u = analyze.build_graphs(self.nodes, self.links)

    def test_hub_of_a_pure_star_has_betweenness_one(self):
        _, u = analyze.build_graphs(*star(6))
        bt = analyze.compute_betweenness_centrality(u)
        self.assertAlmostEqual(bt["h"], 1.0)
        self.assertTrue(all(bt[f"s{i}"] == 0 for i in range(1, 7)))

    def test_kcore(self):
        core = analyze.compute_kcore(self.u)
        self.assertEqual(core["h"], 3)      # h, s1, s2, s3 form a 4-clique
        self.assertEqual(core["s1"], 3)
        self.assertEqual(core["s6"], 1)

    def test_pagerank_sums_to_one(self):
        self.assertAlmostEqual(sum(analyze.compute_pagerank(self.u).values()), 1.0, places=6)

    def test_pagerank_ignores_which_side_declared_a_link(self):
        _, a = analyze.build_graphs(self.nodes, [{"source": "h", "target": "s1"}, {"source": "s1", "target": "s2"}])
        _, b = analyze.build_graphs(self.nodes, [{"source": "s1", "target": "h"}, {"source": "s2", "target": "s1"}])
        self.assertEqual(analyze.compute_pagerank(a), analyze.compute_pagerank(b))

    def test_communities_are_deterministic_and_cover_every_node(self):
        a = analyze.detect_communities(self.u)
        b = analyze.detect_communities(self.u)
        self.assertEqual([sorted(c) for c in a], [sorted(c) for c in b])
        self.assertEqual(sorted(n for c in a for n in c), sorted(self.u.nodes))

    def test_top_n_is_sorted_and_truncated(self):
        top = analyze.get_top_n({"a": 0.1, "b": 0.9, "c": 0.5}, n=2)
        self.assertEqual([t["entity"] for t in top], ["b", "c"])

    def test_components(self):
        _, u = analyze.build_graphs([{"id": x} for x in "abc"], [{"source": "a", "target": "b"}])
        info = analyze.analyze_connected_components(u)
        self.assertEqual(info["num_components"], 2)
        self.assertEqual(info["largest_size"], 2)


class HubRemoved(unittest.TestCase):
    """Hub h; behind it a chain s1-s2-s3-s4 and a triangle s5-s6-s7."""

    def setUp(self):
        nodes, links = star(8, extra=[("s1", "s2"), ("s2", "s3"), ("s3", "s4"),
                                      ("s5", "s6"), ("s6", "s7"), ("s5", "s7")])
        _, self.u = analyze.build_graphs(nodes, links)

    def test_hub_is_the_highest_degree_entity(self):
        self.assertEqual(analyze.find_hub(self.u), "h")

    def test_ranks_without_the_hub(self):
        out = analyze.hub_removed_betweenness(self.u, "h", resamples=20)
        self.assertNotIn("h", out)
        self.assertEqual(out["s2"]["rank"], 1)          # middle of the chain
        self.assertEqual(out["s2"]["rank"], out["s3"]["rank"])
        self.assertEqual(out["s8"]["betweenness_no_hub"], 0)
        for v in out.values():
            self.assertLessEqual(v["rank_lo"], v["rank_hi"])

    def test_same_seed_same_result(self):
        a = analyze.hub_removed_betweenness(self.u, "h", resamples=20, seed=3)
        b = analyze.hub_removed_betweenness(self.u, "h", resamples=20, seed=3)
        self.assertEqual(a, b)

    def test_competition_ranking(self):
        self.assertEqual(analyze._ranks({"a": 3, "b": 3, "c": 1}), {"a": 1, "b": 1, "c": 3})


class Signatures(unittest.TestCase):
    """The published signatures are measured values only (2026-12 sweep): no
    network type is scored and no metric carries an interpretation label."""

    def setUp(self):
        nodes, links = star(8, extra=[("s1", "s2"), ("s2", "s3"), ("s1", "s3"), ("s4", "s5")])
        d, u = analyze.build_graphs(nodes, links)
        self.sig = analyze.compute_structural_signatures(
            u, analyze.detect_communities(u),
            analyze.compute_betweenness_centrality(u), analyze.compute_kcore(u))

    def test_no_pattern_scores_or_labels(self):
        self.assertNotIn("pattern_match", self.sig)
        for name, metric in self.sig.items():
            if isinstance(metric, dict):
                self.assertNotIn("interpretation", metric, name)
                self.assertNotIn("matches", metric, name)

    def test_values_are_json_and_present(self):
        json.dumps(self.sig)
        for key in ("degree_distribution", "assortativity", "transitivity", "centralization",
                    "broker_detection", "core_periphery"):
            self.assertIn(key, self.sig)

    def test_modularity_on_a_given_graph_ignores_groups_of_one(self):
        nodes, links = star(6, extra=[("s1", "s2"), ("s2", "s3"), ("s1", "s3"), ("s4", "s5")])
        _, u = analyze.build_graphs(nodes, links)
        g = u.copy()
        g.remove_node("h")
        partition = analyze.detect_communities(g)
        sig = analyze.compute_structural_signatures(
            u, partition, analyze.compute_betweenness_centrality(u), analyze.compute_kcore(u), modularity_graph=g)
        self.assertEqual(sig["modularity"]["num_communities"], 2)     # the triangle and the pair; s6 is alone
        self.assertEqual(sig["modularity"]["sizes"], [3, 2])

    def test_no_direction_based_measures(self):
        self.assertNotIn("reciprocity", self.sig)
        self.assertNotIn("triad_census", self.sig)

    def test_small_graph_is_refused(self):
        d, u = analyze.build_graphs([{"id": "a"}, {"id": "b"}], [{"source": "a", "target": "b"}])
        self.assertIn("error", analyze.compute_structural_signatures(u, [], {}, {}))


class Toon(unittest.TestCase):
    def test_escape(self):
        self.assertEqual(toon_export.escape("a,b|c"), "a;b/c")
        self.assertEqual(toon_export.escape(None), "")

    def test_header_counts_come_from_the_data(self):
        nodes = [{"id": "a", "name": "A", "cluster": "x"}, {"id": "b", "name": "B, Inc", "cluster": "y"}]
        graph = {"nodes": nodes, "links": [{"source": "a", "target": "b", "bidirectional": True}]}
        with tempfile.TemporaryDirectory() as tmp:
            root = pathlib.Path(tmp)
            (root / "graph.json").write_text(json.dumps(graph))
            with mock.patch.object(toon_export, "SITE_DATA", root):
                toon_export.main()
            out = (root / "graph.toon").read_text()
        self.assertIn("2 entities, 1 connections", out.splitlines()[0])
        self.assertIn("entities[2]", out)
        self.assertIn("connections[1]", out)
        self.assertIn("B; Inc", out)


class Ftm(unittest.TestCase):
    def test_schema_priority(self):
        self.assertEqual(ftm_export.determine_schema({"Person": True, "Organization": True}), "Person")
        self.assertEqual(ftm_export.determine_schema({"Property": True, "Person": True}), "RealEstate")
        self.assertEqual(ftm_export.determine_schema({"ShellCompany": True}), "Company")
        self.assertEqual(ftm_export.determine_schema({}), "LegalEntity")

    def test_entity(self):
        e = ftm_export.convert_entity("x", {"name": "X Co", "@type": {"Organization": True}, "cluster": "c"})
        self.assertEqual((e["id"], e["schema"]), ("x", "Organization"))
        self.assertEqual(e["properties"]["name"], ["X Co"])
        self.assertEqual(e["datasets"], [ftm_export.DATASET_ID])

    def test_flow_beneficiary_is_the_entity_or_the_paid_to_recipient(self):
        plain = ftm_export.convert_flow("f1", {"source": "a", "destination": "b", "amount": "$1M"})
        self.assertEqual(plain["properties"]["beneficiary"], ["b"])
        stand_in = ftm_export.convert_flow("f2", {"source": "a", "destination": "b", "amount": "$1M",
                                                  "paid_to": "A class (and fund)"})
        self.assertEqual(stand_in["properties"]["beneficiary"], ["recipient-a-class-and-fund"])
        rec = ftm_export.convert_recipient("A class (and fund)")
        self.assertEqual((rec["id"], rec["schema"], rec["properties"]["name"]),
                         ("recipient-a-class-and-fund", "LegalEntity", ["A class (and fund)"]))

    def test_connection_schema(self):
        self.assertEqual(ftm_export.convert_connection("a", "b", {"rel_type": "familial"})["schema"], "Family")
        c = ftm_export.convert_connection("a", "b", None)
        self.assertEqual((c["schema"], c["id"]), ("UnknownLink", "conn-a-b"))


class Parity(unittest.TestCase):
    """check_parity.compare on a triangle (epstein, a, b) with a pendant c on a."""

    def data(self):
        def node(i, cc, inbound, one_way):
            return {"id": i, "clustering_coeff": cc, "inbound_count": inbound, "unidirectional_out": one_way}
        graph = {
            "nodes": [node("epstein", 100, 2, 0), node("a", 100 / 3, 1, 2), node("b", 100, 1, 1), node("c", 0, 1, 0)],
            "links": [{"source": "a", "target": "epstein"}, {"source": "b", "target": "epstein"},
                      {"source": "a", "target": "b"}, {"source": "a", "target": "c"}],
        }
        analysis = {"hop_distance": {"from_epstein": {"wave_0": ["epstein"], "wave_1": ["a", "b"], "wave_2": ["c"]}}}
        nxj = {"nodes": {i: {} for i in ("epstein", "a", "b", "c")}, "meta": {"edges": 4}}
        return graph, analysis, nxj

    def test_agreement(self):
        self.assertEqual(check_parity.compare(*self.data()), [])

    def test_each_measure_is_checked(self):
        graph, analysis, nxj = self.data()
        graph["nodes"][3]["clustering_coeff"] = 50
        graph["nodes"][2]["inbound_count"] = 3
        waves = analysis["hop_distance"]["from_epstein"]
        waves["wave_1"].append("c")
        waves["wave_2"].remove("c")
        del nxj["nodes"]["c"]
        bad = " ".join(check_parity.compare(graph, analysis, nxj))
        for word in ("clustering c", "degree b", "hop distance c", "networkx.json nodes"):
            self.assertIn(word, bad)


if __name__ == "__main__":
    unittest.main()
