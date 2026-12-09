"""Tests for the reconcile review policy: cd scripts && python3 -m unittest test_reconcile_common"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import reconcile_common as rc  # noqa: E402


class Decide(unittest.TestCase):
    def test_keeps_current(self):
        self.assertEqual(rc.decide("trump", "Q22686", "Q3713655", {}), "Q22686")

    def test_rejected_current_is_dropped_for_clean_found(self):
        r = {"rejected": {"Q1": "wrong"}}
        self.assertEqual(rc.decide("x", "Q1", "Q2", r), "Q2")

    def test_rejected_found_is_never_used(self):
        r = {"rejected": {"Q3713655": "Jr."}}
        self.assertIsNone(rc.decide("trump", None, "Q3713655", r))

    def test_confirmed_wins(self):
        self.assertEqual(rc.decide("x", "Q1", "Q2", {"confirmed": "Q9"}), "Q9")

    def test_none_means_none(self):
        self.assertIsNone(rc.decide("x", None, "Q2", {"none": "no item"}))


class Guard(unittest.TestCase):
    def test_unexplained_change_flagged(self):
        problems = rc.check_guard({"trump": "Q22686"}, {"trump": "Q3713655"}, {})
        self.assertEqual(len(problems), 1)

    def test_unexplained_drop_flagged(self):
        self.assertEqual(len(rc.check_guard({"a": "Q1"}, {}, {})), 1)

    def test_rejection_explains_change(self):
        reviews = {"a": {"rejected": {"Q1": "namesake"}}}
        self.assertEqual(rc.check_guard({"a": "Q1"}, {}, reviews), [])

    def test_confirmed_explains_change(self):
        reviews = {"a": {"confirmed": "Q2"}}
        self.assertEqual(rc.check_guard({"a": "Q1"}, {"a": "Q2"}, reviews), [])

    def test_additions_need_no_review(self):
        self.assertEqual(rc.check_guard({}, {"a": "Q1"}, {}), [])

    def test_write_refused(self):
        with self.assertRaises(rc.ReviewGuardError):
            rc.write_outputs(Path("/nonexistent/x.cue"), "", old={"a": "Q1"}, new={},
                             reviews={}, out_dir=None)


class Render(unittest.TestCase):
    def test_field_and_comments(self):
        reviews = {"apollo": {"confirmed": "0001411494", "rejected": {"0001858681": "post-2022"}}}
        text = rc.render_overlay("sec_cik", ["h"], {"apollo": "0001411494"}, reviews,
                                 ["apollo", "ubs"], {"apollo": ["why"]})
        self.assertIn('\tapollo: external_ids: sec_cik: "0001411494"', text)
        self.assertIn("\t// apollo: REJECTED 0001858681 — post-2022", text)
        self.assertIn("\t// apollo: why", text)
        self.assertNotIn("ubs:", text)

    def test_accepted_ids_by_field(self):
        ents = {"a": {"external_ids": {"sec_cik": "1"}}, "b": {"external_ids": {}}, "c": {}}
        self.assertEqual(rc.accepted_ids(ents, "sec_cik"), {"a": "1"})


class Names(unittest.TestCase):
    def test_namesakes_disagree(self):
        self.assertFalse(rc.names_agree("Bill Gates", ["Billy Bates"]))
        self.assertFalse(rc.names_agree("Gordon Brown", ["Gord Brown"]))
        self.assertFalse(rc.names_agree("Stephen Hawking", ["Richard Hawkins"]))
        self.assertFalse(rc.names_agree("Sergey Brin", ["Birin Sergej YUrevich"]))

    def test_same_name_agrees(self):
        self.assertTrue(rc.names_agree("Boris Nikolic", ["Boris Nikolić"]))
        self.assertTrue(rc.names_agree("Pam Bondi", ["Pam Bondi"]))

    def test_birth_years(self):
        self.assertTrue(rc.years_conflict("1955-10-28", ["1963-12-07"]))
        self.assertFalse(rc.years_conflict("1955-10-28", ["1955"]))
        self.assertFalse(rc.years_conflict(None, ["1963"]))
        self.assertFalse(rc.years_conflict("1955-10-28", []))


if __name__ == "__main__":
    unittest.main()
