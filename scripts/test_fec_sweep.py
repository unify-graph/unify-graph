"""Unit tests for the FEC sweep's accept rule (ticket 77); synthetic rows, no network."""
import unittest

import fec_sweep as f


def row(sub, name, employer="ACME WIDGETS", cycle=2010):
    return {"SUB_ID": str(sub), "NAME": name, "EMPLOYER": employer, "OCCUPATION": "", "cycle": cycle}


def run(entity_names, rs, words=frozenset({"acme"})):
    """decide() for one entity "p" with the given names and rows."""
    names = {"p": [f.parse_entity_name(n) for n in entity_names]}
    return f.decide({"p": {}}, {"p": set(words)}, {"p": {r["SUB_ID"]: r for r in rs}}, names)


def accepted_ids(result):
    return {r["SUB_ID"] for r in result[0].get("p", [])}


class MiddleInitialTest(unittest.TestCase):
    def test_row_initial(self):
        self.assertEqual(f.row_initial(f.parse_fec_name("DOE, JOHN W MR")), "w")
        self.assertEqual(f.row_initial(f.parse_fec_name("DOE, JOHN P. HON")), "p")
        self.assertIsNone(f.row_initial(f.parse_fec_name("DOE, JOHN MR")))
        self.assertIsNone(f.row_initial(f.parse_fec_name("DOE, JOHN THE HONORABLE")))
        self.assertIsNone(f.row_initial(f.parse_fec_name("DOE, JOHN PROFESSOR")))
        self.assertIsNone(f.row_initial(f.parse_fec_name("DOE, JOHN")))
        self.assertEqual(f.row_initial(f.parse_fec_name("DOE, JOHN DAVID")), "d")

    def test_documented_initial_wins_over_most_common(self):
        rs = [row(1, "DOE, JOHN Q"), row(2, "DOE, JOHN Q"), row(3, "DOE, JOHN P"), row(4, "DOE, JOHN")]
        acc, review = run(["John Doe", "John P. Doe"], rs)
        self.assertEqual(accepted_ids((acc, review)), {"3", "4"})
        moved = [r for r in review if "middle initial" in r[4]]
        self.assertEqual(len(moved), 1)
        self.assertEqual(moved[0][2], 2)
        self.assertIn("documented", moved[0][4])

    def test_most_common_initial_when_undocumented(self):
        rs = [row(1, "DOE, JOHN W"), row(2, "DOE, JOHN W MR"), row(3, "DOE, JOHN L"), row(4, "DOE, JOHN MR")]
        acc, review = run(["John Doe"], rs)
        self.assertEqual(accepted_ids((acc, review)), {"1", "2", "4"})
        moved = [r for r in review if "middle initial" in r[4]]
        self.assertEqual([(m[2], m[3]) for m in moved], [(1, 1)])
        self.assertIn("most common", moved[0][4])

    def test_tie_sends_every_initialled_row_to_review(self):
        rs = [row(1, "DOE, JOHN W"), row(2, "DOE, JOHN L"), row(3, "DOE, JOHN")]
        acc, _ = run(["John Doe"], rs)
        self.assertEqual(accepted_ids((acc, None)), {"3"})

    def test_honorific_only_and_no_initial_stay_accepted(self):
        rs = [row(1, "DOE, JOHN MR"), row(2, "DOE, JOHN"), row(3, "DOE, JOHN THE HONORABLE")]
        acc, review = run(["John Doe"], rs)
        self.assertEqual(accepted_ids((acc, review)), {"1", "2", "3"})
        self.assertFalse(review)

    def test_all_moved_leaves_entity_out_of_accepted(self):
        rs = [row(1, "DOE, JOHN Q")]
        acc, review = run(["John Doe", "John P. Doe"], rs)
        self.assertNotIn("p", acc)
        self.assertEqual(len(review), 1)

    def test_uncorroborated_count_unchanged(self):
        rs = [row(1, "DOE, JOHN W"), row(2, "DOE, JOHN W"), row(3, "DOE, JOHN L"),
              row(4, "DOE, JOHN W", employer="OTHER CO")]
        _, review = run(["John Doe"], rs)
        unc = [r for r in review if "uncorroborated" in r[4]]
        self.assertEqual([(u[2], u[3]) for u in unc], [(1, 0)])

    def test_never_accepts_more_than_employer_rule(self):
        rs = [row(i, n, e) for i, (n, e) in enumerate([
            ("DOE, JOHN W", "ACME"), ("DOE, JOHN W", "OTHER"), ("DOE, JOHN", "OTHER"),
            ("DOE, JOHN L", "ACME"), ("DOE, JOHN P", "ACME"), ("DOE, JOHN", "ACME")])]
        corroborated = {r["SUB_ID"] for r in rs if f.employer_hit(r, {"acme"})}
        for names in (["John Doe"], ["John Doe", "John P. Doe"], ["John W. Doe"]):
            self.assertLessEqual(accepted_ids(run(names, rs)), corroborated)



def key(r):
    return f.group_key(r)


def grp(r, n=1):
    return {"rows": n, "cycles": "2010", "reason": "x"}


class MaintainerReviewTest(unittest.TestCase):
    """fec_review.cue decisions (accept / reject per --inspect row group)."""

    def test_group_key_is_the_inspect_group(self):
        a = dict(row(1, "DOE, JOHN"), STATE="NY")
        b = dict(row(2, "DOE, JOHN"), STATE="NY")
        c = dict(row(3, "DOE, JOHN"), STATE="CT")
        self.assertEqual(key(a), key(b))
        self.assertNotEqual(key(a), key(c))
        self.assertRegex(key(a), r"^[0-9a-f]{16}$")
        for field in ("DOE", "ACME", "NY"):
            self.assertNotIn(field.lower(), key(a))

    def test_accepted_group_enters_as_it_stands(self):
        # uncorroborated and with a conflicting initial: accepted only because a person decided
        r1, r2 = row(1, "DOE, JOHN Q", employer="OTHER CO"), row(2, "DOE, JOHN", employer="OTHER CO")
        dec = {"accept": {"p": {key(r1): grp(r1)}}}
        names = {"p": [f.parse_entity_name("John P. Doe")]}
        acc, review = f.decide({"p": {}}, {"p": {"acme"}}, {"p": {"1": r1, "2": r2}}, names, dec)
        self.assertEqual({r["SUB_ID"] for r in acc["p"]}, {"1"})
        self.assertEqual([x[2] for x in review], [1])  # r2 still in review

    def test_rejected_group_never_enters_and_is_listed(self):
        r1, r2 = row(1, "DOE, JOHN"), row(2, "DOE, JOHN", employer="OTHER CO")
        dec = {"reject": {"p": {key(r1): grp(r1)}}}
        acc, review = f.decide({"p": {}}, {"p": {"acme"}}, {"p": {"1": r1, "2": r2}}, {"p": []}, dec)
        self.assertNotIn("p", acc)  # the corroborated row was rejected by hand
        reasons = {x[4]: x[2] for x in review}
        self.assertEqual(sum(v for k, v in reasons.items() if "rejected in maintainer review" in k), 1)
        self.assertEqual(sum(v for k, v in reasons.items() if "rejected" not in k), 1)

    def test_no_decisions_changes_nothing(self):
        rs = [row(1, "DOE, JOHN W"), row(2, "DOE, JOHN W"), row(3, "DOE, JOHN L"),
              row(4, "DOE, JOHN", employer="OTHER")]
        args = ({"p": {}}, {"p": {"acme"}}, {"p": {r["SUB_ID"]: r for r in rs}},
                {"p": [f.parse_entity_name("John Doe")]})
        self.assertEqual(f.decide(*args), f.decide(*args, {"accept": {}, "reject": {}}))

    def test_stale_review_reports_missing_and_changed_groups(self):
        r1, r2 = row(1, "DOE, JOHN"), row(2, "DOE, JOHN")
        dec = {"accept": {"p": {key(r1): grp(r1, 3), "0123456789abcdef": grp(r1)}}, "reject": {}}
        stale = f.stale_review(dec, {"p": {"1": r1, "2": r2}})
        self.assertEqual(sorted((s[1], s[2], s[3]) for s in stale),
                         sorted([(key(r1), 3, 2), ("0123456789abcdef", 1, 0)]))
        self.assertEqual(f.stale_review({"accept": {"p": {key(r1): grp(r1, 2)}}}, {"p": {"1": r1, "2": r2}}), [])


class CandidateIdTest(unittest.TestCase):
    def test_hand_ids_win_and_skip_review(self):
        tgt = {"pol": {"name": "Jane Roe", "@type": {"Person": True, "Politician": True}}}
        cands = {2008: {"P80000001": {"CAND_NAME": "ROE, JANE"}, "S8XX00001": {"CAND_NAME": "ROE, JANE"}}}
        hand = {"pol": {"ids": ["P80000001", "S8XX00001"], "note": "hand-checked"}}
        ids, review = f.candidate_ids(tgt, cands, True, hand)
        self.assertEqual(ids, {"pol": ["P80000001", "S8XX00001"]})
        self.assertEqual(review, [])

    def test_render_ids_keeps_single_ids_as_strings(self):
        hand = {"b": {"ids": ["P1", "S2"], "note": "hand-checked on 2026-12-12"}}
        text = f.render_ids({"a": ["P80001571"], "b": ["P1", "S2"]}, "// meta", hand)
        self.assertIn('\ta: external_ids: fec_candidate: "P80001571"', text)
        self.assertIn('\tb: external_ids: fec_candidate: ["P1", "S2"]', text)
        self.assertIn("\t// b: hand-checked on 2026-12-12", text)


class LeakTest(unittest.TestCase):
    def test_zip_inside_a_committee_id_is_not_a_leak(self):
        r = {"ZIP_CODE": "100225555"}
        ok = {"FEC-2000-p": {"description": "Recipients: X (C00100225) $1.00. FEC filing IDs: none",
                             "doc_type": "financial_record", "source": "s"}}
        bad = {"FEC-2000-p": {"description": "Recipients: X 10022 $1.00. FEC filing IDs: none",
                              "doc_type": "financial_record", "source": "s"}}
        self.assertEqual(f.leaks(ok, [r]), [])
        self.assertTrue(f.leaks(bad, [r]))


if __name__ == "__main__":
    unittest.main()
