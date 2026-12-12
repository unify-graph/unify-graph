"""Tests for scripts/gleif_sweep.py (SRC-027, ticket 88). No network: the
GLEIF lookups are replaced with fixtures."""
import unittest
from unittest import mock

import gleif_sweep as g


def rec(lei, name, jur="US-DE", others=(), reg="ISSUED"):
    return g.Rec(lei, name, [name, *others], jur, jur.split("-")[0], "ACTIVE", reg)


A = rec("AAAAAAAAAAAAAAAAAA00", "EXAMPLE BANK, INC.")
B = rec("BBBBBBBBBBBBBBBBBB00", "EXAMPLE BANK INC", "GB")


class Choose(unittest.TestCase):
    def setUp(self):
        self.records = {A.lei: A, B.lei: B}
        self.searches = {}
        p1 = mock.patch.object(g, "record", side_effect=lambda lei: self.records.get(lei))
        p2 = mock.patch.object(g, "search", side_effect=lambda name, by: self.searches.get((by, name), []))
        p1.start(), p2.start()
        self.addCleanup(mock.patch.stopall)

    def ent(self, **kw):
        e = {"name": "Example Bank", "@type": {"Organization": True}, "nationality": "United States",
             "external_ids": {"wikidata": "Q1"}}
        e.update(kw)
        return e

    def test_wikidata_lei_with_agreeing_name_is_written(self):
        o = g.choose(self.ent(), [A.lei], None, set())
        self.assertEqual(o.lei, A.lei)
        self.assertIn("Wikidata P1278", o.why)

    def test_wikidata_lei_with_other_name_goes_to_review(self):
        self.records[A.lei] = rec(A.lei, "UNRELATED HOLDINGS LLC")
        o = g.choose(self.ent(), [A.lei], None, set())
        self.assertIsNone(o.lei)
        self.assertTrue(o.review)

    def test_sec_route_picks_unique_name_and_jurisdiction(self):
        self.searches[("legalName", "EXAMPLE BANK INC")] = [A, B]
        sec = {"name": "EXAMPLE BANK INC", "former": [], "state": "DE"}
        o = g.choose(self.ent(), [], sec, set())
        self.assertEqual(o.lei, A.lei)   # B is in GB, not Delaware

    def test_wikidata_and_sec_disagree_goes_to_review(self):
        self.searches[("legalName", "EXAMPLE BANK INC")] = [A]
        sec = {"name": "EXAMPLE BANK INC", "former": [], "state": "DE"}
        self.records[B.lei] = rec(B.lei, "EXAMPLE BANK INC", "US-DE")
        o = g.choose(self.ent(), [B.lei], sec, set())
        self.assertIsNone(o.lei)
        self.assertIn("disagree", o.review)

    def test_name_only_match_never_written(self):
        # A unique exact name in the entity's country is still only a name match.
        self.searches[("names", "Example Bank")] = [A]
        o = g.choose(self.ent(), [], None, set())
        self.assertIsNone(o.lei)
        self.assertTrue(o.review.startswith("name match only"))

    def test_rejected_lei_never_used(self):
        o = g.choose(self.ent(), [A.lei], None, {A.lei})
        self.assertIsNone(o.lei)


class Relationships(unittest.TestCase):
    ATTRS = {"relationship": {"endNode": {"id": "PPPPPPPPPPPPPPPPPP00"}, "type": "IS_DIRECTLY_CONSOLIDATED_BY",
                              "status": "ACTIVE", "periods": []},
             "registration": {"status": "PUBLISHED"}}

    def test_parent_must_be_an_entity(self):
        with mock.patch.object(g, "parent_relationship", return_value=self.ATTRS):
            self.assertEqual(g.relationships({"child": "CCCCCCCCCCCCCCCCCC00"}), {})
            rels = g.relationships({"child": "CCCCCCCCCCCCCCCCCC00", "parent": "PPPPPPPPPPPPPPPPPP00"})
        self.assertEqual(list(rels), ["GLEIF-RR-CCCCCCCCCCCCCCCCCC00-PPPPPPPPPPPPPPPPPP00"])
        self.assertEqual(rels["GLEIF-RR-CCCCCCCCCCCCCCCCCC00-PPPPPPPPPPPPPPPPPP00"]["kinds"], ["direct", "ultimate"])

    def test_existing_connection_gets_evidence_only(self):
        rels = {"GLEIF-RR-X": {"child": "c", "parent": "p", "child_lei": "C", "parent_lei": "P",
                               "kinds": ["direct"], "attrs": self.ATTRS}}
        ents = {"c": {"name": "C"}, "p": {"name": "P", "connections": {"c": True}}}
        out = g.render_documents(["h"], rels, ents, set())
        self.assertIn('p: connection_details: c: evidence: {"GLEIF-RR-X": "documentary"}', out)
        self.assertNotIn("connections:", out)
        ents["p"]["connections"] = {}
        out = g.render_documents(["h"], rels, ents, set())
        self.assertIn("c: connections: p: true", out)


if __name__ == "__main__":
    unittest.main()
