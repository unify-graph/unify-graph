"""Tests for scripts/check_site_data.py: cd scripts && python3 -m unittest test_check_site_data"""
import json
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_site_data as csd  # noqa: E402

CLEAN = {"bill_clinton": {"qid": "Q1124", "properties": {"occupation": ["lawyer"], "doc_type": ["email"]}}}


class SiteData(unittest.TestCase):
    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())

    def write_wd(self, data):
        (self.dir / "wikidata_enriched.json").write_text(json.dumps(data))

    def run_check(self):
        return list(csd.problems(self.dir))

    def test_empty_dir_ok(self):
        self.assertEqual(self.run_check(), [])

    def test_clean_wikidata_ok(self):
        # the word "email" as a value is fine; only the key and addresses are not
        self.write_wd(CLEAN)
        self.assertEqual(self.run_check(), [])

    def test_propublica_file_fails(self):
        (self.dir / "propublica_enriched.json").write_text("{}")
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("propublica_enriched.json", p[0])

    def test_empty_export_fails(self):
        # graph.gexf once built as 0 bytes without failing the build (ticket 65)
        (self.dir / "graph.gexf").write_bytes(b"")
        (self.dir / "graph.json").write_text("{}")
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("graph.gexf", p[0])
        self.assertIn("empty", p[0])

    def test_forbidden_keys_fail(self):
        for key in sorted(csd.FORBIDDEN_KEYS):
            with self.subTest(key=key):
                self.write_wd({"x": {"properties": {key: ["Someone"]}}})
                p = self.run_check()
                self.assertEqual(len(p), 1)
                self.assertIn(repr(key), p[0])

    def test_email_value_fails(self):
        self.write_wd({"x": {"properties": {"website": ["mailto:someone@example.org"]}}})
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("email-shaped", p[0])

    def test_main_exit_codes(self):
        self.write_wd(CLEAN)
        self.assertEqual(csd.main(["x", str(self.dir)]), 0)
        (self.dir / "propublica_enriched.json").write_text("{}")
        self.assertEqual(csd.main(["x", str(self.dir)]), 1)


if __name__ == "__main__":
    unittest.main()
