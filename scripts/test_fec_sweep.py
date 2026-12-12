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


if __name__ == "__main__":
    unittest.main()
