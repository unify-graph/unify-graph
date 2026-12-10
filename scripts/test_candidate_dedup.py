"""Candidate dedup against entities (ticket 57):
cd scripts && python3 -m unittest test_candidate_dedup

Synthetic names only. An exact or alias match with an entity drops the
candidate; a fuzzy match (a one-letter variant) keeps it, flagged with
possible_duplicate_of for a human to merge or keep apart.
"""
import copy
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _match  # noqa: E402
import candidate_sweep as cs  # noqa: E402

SALT = "ab" * 32
TODAY = "2026-12-09"
ENTITIES = {
    "zelda_quixwell": {"name": "Zelda Quixwell", "aliases": ["Zel Quixwell-Ober"]},
    "orrin_blatchford": {"name": "Orrin Blatchford"},
}


def rec(name, slug, src=cs.SRC_EXPOSED, aliases=(), docs=3):
    """One source record as person_records() builds it."""
    return {"src": src, "slug": slug, "name": name, "aliases": list(aliases),
            "docs": docs if src == cs.SRC_EXPOSED else None,
            "flights": 0 if src == cs.SRC_EXPOSED else None,
            "category": "", "victim_words": False, "protected": None}


def matcher(entities=ENTITIES):
    ents = [{"id": k, **v} for k, v in entities.items()]
    return _match.Matcher(ents, _match.entity_names, ident=lambda e: e["id"])


def run(recs, existing=None, local=None, entities=ENTITIES):
    """sweep() then merge(), as main() calls them. Returns (records, local, stats)."""
    existing = copy.deepcopy(existing or {})
    local = copy.deepcopy(local or {"salt": SALT, "protected": {}, "hashed": {}})
    stats = cs.Stats()
    groups = cs.sweep(entities, recs, {}, stats)
    out = cs.merge(existing, groups, matcher(entities), local, TODAY, stats)
    return out, local, stats


class Intake(unittest.TestCase):
    def test_one_letter_variant_is_kept_and_flagged(self):
        out, local, stats = run([rec("Zelda Quixwall", "zelda-quixwall")])
        h = cs.sha(SALT, "zelda_quixwall")
        self.assertIn(h, out)
        self.assertEqual(out[h]["status"], "pending")
        self.assertEqual(local["hashed"][h]["possible_duplicate_of"], "zelda_quixwell")
        self.assertEqual(stats.get("flag_possible_duplicate.epstein_exposed"), 1)

    def test_exact_name_match_still_drops(self):
        out, local, stats = run([rec("Zelda Quixwell", "zq-2")])
        self.assertEqual(out, {})
        self.assertEqual(local["hashed"], {})
        self.assertEqual(stats.get("drop_entity_name.epstein_exposed"), 1)

    def test_alias_match_still_drops(self):
        out, _, _ = run([rec("Zel Quixwell-Ober", "zqo")])
        self.assertEqual(out, {})

    def test_unrelated_name_is_not_flagged(self):
        out, local, _ = run([rec("Petra Vandermolen", "pv")])
        h = cs.sha(SALT, "petra_vandermolen")
        self.assertIn(h, out)
        self.assertNotIn("possible_duplicate_of", out[h])
        self.assertNotIn("possible_duplicate_of", local["hashed"][h])


class ExistingRecords(unittest.TestCase):
    """A pending record committed before a similar entity existed (the ticket
    57 case: an entity promoted later, the record not seen again)."""

    def first(self, recs):
        return run(recs, entities={})

    def test_hashed_record_unseen_is_flagged_not_dropped(self):
        out0, local0, _ = self.first([rec("Zelda Quixwall", "zelda-quixwall")])
        out, local, stats = run([], existing=out0, local=local0)
        h = cs.sha(SALT, "zelda_quixwall")
        self.assertIn(h, out)
        self.assertEqual(out[h][cs.DUP], cs.sha(SALT, cs.DUP, "zelda_quixwell"))
        self.assertEqual(local["hashed"][h][cs.DUP], "zelda_quixwell")
        self.assertEqual(stats.get("pending_flagged_now_entity"), 1)
        self.assertNotIn("pending_dropped_now_entity", stats)

    def test_hashed_record_seen_again_is_flagged(self):
        out0, local0, _ = self.first([rec("Zelda Quixwall", "zelda-quixwall")])
        out, local, _ = run([rec("Zelda Quixwall", "zelda-quixwall")], existing=out0, local=local0)
        h = cs.sha(SALT, "zelda_quixwall")
        self.assertEqual(local["hashed"][h][cs.DUP], "zelda_quixwell")
        self.assertEqual(local["hashed"][h]["extractions"], {cs.SRC_EXPOSED: "zelda-quixwall"})

    def test_plain_record_is_flagged_with_plain_id(self):
        r = dict(rec("Zelda Quixwall", "zelda-quixwall"), category="celebrity")
        out0, local0, _ = self.first([r])
        self.assertIn("zelda_quixwall", out0)
        out, _, _ = run([], existing=out0, local=local0)
        self.assertEqual(out["zelda_quixwall"][cs.DUP], "zelda_quixwell")

    def test_exact_match_unseen_still_drops(self):
        out0, local0, _ = self.first([rec("Orrin Blatchford", "ob")])
        out, local, stats = run([], existing=out0, local=local0)
        self.assertEqual(out, {})
        self.assertEqual(local["hashed"], {})
        self.assertEqual(stats.get("pending_dropped_now_entity"), 1)

    def test_flag_cleared_when_entity_no_longer_similar(self):
        out0, local0, _ = self.first([rec("Zelda Quixwall", "zelda-quixwall")])
        out1, local1, _ = run([], existing=out0, local=local0)
        out, local, _ = run([], existing=out1, local=local1,
                            entities={"orrin_blatchford": ENTITIES["orrin_blatchford"]})
        h = cs.sha(SALT, "zelda_quixwall")
        self.assertNotIn(cs.DUP, out[h])
        self.assertNotIn(cs.DUP, local["hashed"][h])

    def test_human_and_decided_records_are_never_flagged(self):
        out0, local0, _ = self.first([rec("Zelda Quixwall", "zelda-quixwall")])
        h = cs.sha(SALT, "zelda_quixwall")
        out0[h].update(status="rejected", reason="namesake")
        out, local, _ = run([rec("Zelda Quixwall", "zelda-quixwall")], existing=out0, local=local0)
        self.assertNotIn(cs.DUP, out[h])
        self.assertEqual(out[h]["status"], "rejected")


class Rerun(unittest.TestCase):
    def test_second_run_is_a_no_op(self):
        recs = [rec("Zelda Quixwall", "zelda-quixwall"), rec("Petra Vandermolen", "pv"),
                rec("Orrin Blatchfort", "obt", src=cs.SRC_RHS)]
        out1, local1, _ = run(recs)
        out2, local2, _ = run(recs, existing=out1, local=local1)
        self.assertEqual(out2, out1)
        self.assertEqual(local2, local1)
        self.assertEqual(cs.render_block(out2), cs.render_block(out1))

    def test_rerun_of_record_flagged_in_final_pass_is_a_no_op(self):
        out0, local0, _ = run([rec("Zelda Quixwall", "zelda-quixwall")], entities={})
        out1, local1, _ = run([], existing=out0, local=local0)
        out2, local2, _ = run([], existing=out1, local=local1)
        self.assertEqual(out2, out1)
        self.assertEqual(local2, local1)


def keep_apart(out, local, h, eid):
    """A reviewer's keep-apart decision on hashed record h, as written by hand:
    flag removed, kept_apart_from set (hash committed, plain id locally)."""
    out, local = copy.deepcopy(out), copy.deepcopy(local)
    out[h].pop(cs.DUP, None)
    local["hashed"][h].pop(cs.DUP, None)
    out[h][cs.APART] = [cs.sha(SALT, cs.APART, eid)]
    local["hashed"][h][cs.APART] = [eid]
    return out, local


class KeptApart(unittest.TestCase):
    """A reviewer decided the candidate is not the entity it fuzzy-matches."""
    H = cs.sha(SALT, "zelda_quixwall")

    def decided(self):
        out0, local0, _ = run([rec("Zelda Quixwall", "zelda-quixwall")])
        return keep_apart(out0, local0, self.H, "zelda_quixwell")

    def test_rerun_seen_keeps_it_unflagged(self):
        out1, local1 = self.decided()
        out, local, stats = run([rec("Zelda Quixwall", "zelda-quixwall")], existing=out1, local=local1)
        self.assertNotIn(cs.DUP, out[self.H])
        self.assertNotIn(cs.DUP, local["hashed"][self.H])
        self.assertEqual(out[self.H][cs.APART], [cs.sha(SALT, cs.APART, "zelda_quixwell")])
        self.assertEqual(local["hashed"][self.H][cs.APART], ["zelda_quixwell"])
        self.assertEqual(out[self.H]["status"], "pending")
        self.assertEqual((out, local), (out1, local1))

    def test_rerun_unseen_keeps_it_unflagged(self):
        out1, local1 = self.decided()
        out, local, _ = run([], existing=out1, local=local1)
        self.assertEqual((out, local), (out1, local1))

    def test_a_different_similar_entity_still_flags(self):
        out1, local1 = self.decided()
        ents = {**ENTITIES, "zelda_quixwill": {"name": "Zelda Quixwill"}}
        del ents["zelda_quixwell"]
        out, local, _ = run([rec("Zelda Quixwall", "zelda-quixwall")], existing=out1, local=local1,
                            entities=ents)
        self.assertEqual(local["hashed"][self.H][cs.DUP], "zelda_quixwill")
        self.assertEqual(local["hashed"][self.H][cs.APART], ["zelda_quixwell"])

    def test_plain_record_keeps_plain_ids(self):
        r = dict(rec("Zelda Quixwall", "zelda-quixwall"), category="celebrity")
        out0, local0, _ = run([r])
        out0["zelda_quixwall"].pop(cs.DUP)
        out0["zelda_quixwall"][cs.APART] = ["zelda_quixwell"]
        out, _, _ = run([r], existing=out0, local=local0)
        self.assertNotIn(cs.DUP, out["zelda_quixwall"])
        self.assertEqual(out["zelda_quixwall"][cs.APART], ["zelda_quixwell"])
        self.assertIn('kept_apart_from: ["zelda_quixwell"]', cs.render_block(out))


class RejectedSpellingVariant(unittest.TestCase):
    """The maintainer rejects a flagged record as a spelling variant."""
    H = cs.sha(SALT, "zelda_quixwall")

    def test_rejected_record_keeps_its_local_values(self):
        out0, local0, _ = run([rec("Zelda Quixwall", "zelda-quixwall")])
        out0[self.H].update(status="rejected", reason="spelling variant of zelda_quixwell")
        # doc:* corroboration is searched for pending candidates only, so a
        # rejected record's group comes back without the earlier value.
        local0["hashed"][self.H]["extractions"]["doc:doj_ocr"] = "EFTA00000001"
        out0[self.H]["extractions"]["doc:doj_ocr"] = cs.sha(SALT, "doc:doj_ocr", "EFTA00000001")
        out, local, stats = run([rec("Zelda Quixwall", "zelda-quixwall")], existing=out0, local=local0)
        self.assertEqual(out[self.H]["status"], "rejected")
        self.assertEqual(local["hashed"][self.H]["extractions"]["doc:doj_ocr"], "EFTA00000001")
        self.assertEqual(stats.get("suppressed_seen"), 1)


class Output(unittest.TestCase):
    def test_rendered_hashed_record_carries_only_the_hash(self):
        out, _, _ = run([rec("Zelda Quixwall", "zelda-quixwall")])
        block = cs.render_block(out)
        self.assertIn(f'possible_duplicate_of: "{cs.sha(SALT, cs.DUP, "zelda_quixwell")}"', block)
        self.assertNotIn("zelda_quixwell", block)
        self.assertNotIn("Quixwall", block)

    def test_rendered_plain_record_carries_the_entity_id(self):
        r = dict(rec("Zelda Quixwall", "zelda-quixwall"), category="celebrity")
        out, _, _ = run([r])
        self.assertIn('possible_duplicate_of: "zelda_quixwell"', cs.render_block(out))

    def test_fuzzy_tie_flags_the_smallest_entity_id(self):
        ents = {"jon_smithe": {"name": "Jon Smithe"}, "jon_smitha": {"name": "Jon Smitha"}}
        out, local, stats = run([rec("Jon Smith", "js")], entities=ents)
        h = cs.sha(SALT, "jon_smith")
        self.assertEqual(local["hashed"][h][cs.DUP], "jon_smitha")
        self.assertEqual(stats.get("flag_possible_duplicate_tie.epstein_exposed"), 1)


if __name__ == "__main__":
    unittest.main()


class KeepDatesTest(unittest.TestCase):
    """Ticket 83: an unchanged record keeps its last_seen."""

    def test_unchanged_keeps_changed_moves(self):
        existing = {"a": {"key": "a", "status": "pending", "extractions": {"x": "1"}, "last_seen": "2026-01-01"},
                    "b": {"key": "b", "status": "pending", "extractions": {"x": "1"}, "last_seen": "2026-01-01"}}
        records = copy.deepcopy(existing)
        for r in records.values():
            r["last_seen"] = "2026-02-02"
        records["b"]["extractions"]["y"] = "2"
        records["c"] = {"key": "c", "status": "pending", "extractions": {}, "last_seen": "2026-02-02"}
        cs.keep_dates(records, existing)
        self.assertEqual([records[k]["last_seen"] for k in "abc"], ["2026-01-01", "2026-02-02", "2026-02-02"])
