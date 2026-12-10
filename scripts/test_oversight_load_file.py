"""Tests for the Oversight load-file mode (ticket 27):
cd scripts && python3 -m unittest test_oversight_load_file

Fixtures are synthetic (addresses spelled out, no "@"): no name, address,
subject or filename from the real load file appears here.
"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import house_oversight_sweep as h  # noqa: E402

ENTS = {
    "alpha": {"name": "Alice Alpha"},
    "bravo": {"name": "Bob Bravo", "aliases": ["Robert Bravo"]},
    "carol": {"name": "Carol Charlie"},
    "custodian": {"name": "Jeffrey Custodian"},
}


def row(bates, **cols):
    r = {c: "" for c in h.LOAD_FILE_COLUMNS}
    r.update({"Bates Begin": bates, "Bates End": bates, "Custodian/Source": "Custodian, Jeffrey",
              "Document Extension": "", "Date Created": "", "Date Sent": ""})
    for k, v in cols.items():
        r[k.replace("_", " ")] = v
    return r


def hits(rows):
    return {(x.bates, x.entity, x.column) for x in h.match_load_rows(rows, ENTS)}


class MatchLoadRows(unittest.TestCase):
    def test_author_last_first_is_flipped(self):
        self.assertEqual(hits([row("B1", Author="Alpha, Alice")]), {("B1", "alpha", "Author")})

    def test_custodian_is_ignored(self):
        self.assertEqual(hits([row("B2")]), set())

    def test_email_party_alias_matches_display_name_not_address(self):
        r = row("B3", **{"Email From": "Robert Bravo <rb at example dot org>",
                         "Email To": "x <carol.charlie at example dot org>; "})
        self.assertEqual(hits([r]), {("B3", "bravo", "Email From")})

    def test_title_columns_match_but_are_never_flipped(self):
        r = row("B4", **{"Document Title": "Report on Alice Alpha",
                         "Email Subject/Title": "Charlie, Carol and others"})
        self.assertEqual(hits([r]), {("B4", "alpha", "Document Title")})

    def test_original_filename_matches(self):
        self.assertEqual(hits([row("B5", **{"Original Filename": "Bob Bravo notes.pdf"})]),
                         {("B5", "bravo", "Original Filename")})


class LoadFileDocuments(unittest.TestCase):
    ROWS = [
        row("B10", **{"Bates End": "B12", "Document Extension": "msg", "Date Sent": "07/04/2015",
                      "Email From": "Bob Bravo <bb at example dot org>",
                      "Email Subject/Title": "Secret Plan Alpha for Carol Charlie"}),
        row("B20", **{"Document Extension": "docx", "Date Created": "12/31/2009", "Author": "Alpha, Alice"}),
        row("B30", **{"Document Extension": "pdf", "Original Filename": "Carol Charlie dossier.pdf"}),
        row("B40", **{"Document Extension": "msg", "Email To": "Alice Alpha"}),
    ]
    KEEP = {"B10": "reason", "B20": "reason", "B30": "reason"}

    def build(self):
        return h.load_file_documents(self.ROWS, h.match_load_rows(self.ROWS, ENTS), self.KEEP, ENTS)

    def test_only_kept_rows_are_registered(self):
        docs, _ = self.build()
        self.assertEqual(sorted(docs), ["B10", "B20", "B30"])

    def test_email_row(self):
        docs, _ = self.build()
        d = docs["B10"]
        self.assertEqual(d["doc_type"], "email")
        self.assertEqual(d["bates_range"], "B10-B12")
        self.assertEqual(d["date"], "2015-07-04")
        self.assertEqual(d["source"], "House Oversight Committee, Epstein estate records (2025-11-12)")
        self.assertEqual(d["mentions"], {"bravo", "carol"})

    def test_authored_file_uses_date_created(self):
        docs, _ = self.build()
        self.assertEqual(docs["B20"]["doc_type"], "unknown")
        self.assertEqual(docs["B20"]["date"], "2009-12-31")
        self.assertEqual(docs["B20"]["bates_range"], "B20-B20")

    def test_blank_date_is_omitted(self):
        docs, _ = self.build()
        self.assertNotIn("date", docs["B30"])

    def test_citations_only_for_parties_and_authors(self):
        _, ev = self.build()
        self.assertEqual(ev, {"bravo": {"B10": "email"}, "alpha": {"B20": "documentary"}})

    def test_descriptions_carry_no_title_or_address_text(self):
        docs, _ = self.build()
        for d in docs.values():
            for bad in ("Secret", "Plan", "dossier", "example", "@"):
                self.assertNotIn(bad, d["description"])
        self.assertIn("Bob Bravo", docs["B10"]["description"])
        self.assertIn("Alice Alpha", docs["B20"]["description"])


class ReadLoadFile(unittest.TestCase):
    def setUp(self):
        import tempfile
        self.dir = tempfile.TemporaryDirectory()
        self.path = Path(self.dir.name) / "load.csv"
        self.path.write_text("Bates Begin,Bates End,Author\nB1,B2,\"Alpha, Alice\"\n")
        import hashlib
        self.sha = hashlib.sha256(self.path.read_bytes()).hexdigest()

    def tearDown(self):
        self.dir.cleanup()

    def test_reads_rows_when_sha_matches(self):
        rows = h.read_load_file(self.path, self.sha)
        self.assertEqual(rows, [{"Bates Begin": "B1", "Bates End": "B2", "Author": "Alpha, Alice"}])

    def test_sha_mismatch_fails_loudly(self):
        with self.assertRaises(SystemExit):
            h.read_load_file(self.path, "0" * 64)

    def test_missing_file_fails_loudly(self):
        with self.assertRaises(SystemExit):
            h.read_load_file(Path(self.dir.name) / "absent.csv", self.sha)


if __name__ == "__main__":
    unittest.main()
