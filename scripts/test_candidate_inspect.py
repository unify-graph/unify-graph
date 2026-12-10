"""Ticket 62: candidate_inspect shows a hashed record's sources without its name.

Synthetic names only. Run: cd scripts && python3 -m unittest test_candidate_inspect
"""
import unittest

import candidate_inspect as ci


class SourceView(unittest.TestCase):
    def test_hashed_slugs_show_only_ownership(self):
        e = {"name": "Zebulon Quarry",
             "extractions": {"epstein_exposed": "zebulon-quarry", "doc:doj_ocr": "EFTA00000001"},
             "leads": {"rhowardstone_v6": "ottoline-vexby"}}
        v = ci.source_view(e)
        self.assertEqual(v, {"doc:doj_ocr": "EFTA00000001", "epstein_exposed": "own slug",
                             "rhowardstone_v6 (lead)": "SLUG OF ANOTHER NAME"})
        self.assertNotIn("zebulon", repr(v).lower())

    def test_plain_shows_values(self):
        e = {"name": "Zebulon Quarry", "extractions": {"epstein_exposed": "zebulon-quarry"}}
        self.assertEqual(ci.source_view(e, plain=True), {"epstein_exposed": "zebulon-quarry"})


class Find(unittest.TestCase):
    KEYS = {"sha256:" + "ab" * 32, "sha256:" + "ac" * 32, "zebulon_quarry"}

    def test_prefix_and_plain(self):
        self.assertEqual(ci.find(self.KEYS, "abab"), "sha256:" + "ab" * 32)
        self.assertEqual(ci.find(self.KEYS, "abababab"), "sha256:" + "ab" * 32)
        self.assertEqual(ci.find(self.KEYS, "zebulon_quarry"), "zebulon_quarry")

    def test_ambiguous_and_missing_exit(self):
        with self.assertRaises(SystemExit):
            ci.find(self.KEYS, "a")
        with self.assertRaises(SystemExit):
            ci.find(self.KEYS, "ffff0000")


if __name__ == "__main__":
    unittest.main()
