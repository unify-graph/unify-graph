"""Tests for entity_pages.py on a made-up graph:
cd scripts && python3 -m unittest test_entity_pages
"""
import json
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import entity_pages  # noqa: E402


def write(root, **files):
    for name, content in files.items():
        (root / f"{name}.json").write_text(json.dumps(content))


class Pages(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = pathlib.Path(self.tmp.name)
        self.data, self.out = root / "data", root / "entity"
        self.data.mkdir()
        write(self.data,
              graph={"nodes": [
                  {"id": "acme", "name": "Acme <b>& Sons</b>", "cluster": "shell", "types": ["Organization"], "documented": True},
                  {"id": "beta", "name": "Beta Fund", "cluster": "financial", "types": ["Organization"], "documented": False},
                  {"id": "gamma", "name": "Gamma", "cluster": "legal", "types": ["Person"], "documented": True}],
                  "links": [{"source": "acme", "target": "beta"}, {"source": "gamma", "target": "acme"}]},
              entities={"acme": {"role": "Holding <script>", "evidence": {"DOC-1": True, "DOC-9": True},
                                 "external_ids": {"wikidata": "Q1"}, "notes": "PRIVATE NOTE",
                                 "birth_date": "1950-01-01", "connection_details": {"beta": {"rel_type": "financial", "notes": "SECRET"}}},
                        "beta": {}, "gamma": {}},
              documents={"DOC-1": {"description": "A filing", "doc_type": "court_filing", "source": "Court"}},
              flows={"f1": {"source": "acme", "destination": "gamma", "paid_to": "A class", "amount": "$1M", "flow_type": "settlement", "evidence": {}}},
              report={"unevidenced_connections": {"details": [{"entity_a": "acme", "entity_b": "gamma"}]}},
              analysis={"hop_distance": {"from_epstein": {"wave_0": ["acme"], "wave_1": ["beta", "gamma"]}}})
        entity_pages.build(self.data, self.out)

    def tearDown(self):
        self.tmp.cleanup()

    def read(self, name):
        return (self.out / name).read_text()

    def test_one_page_per_entity_and_an_index(self):
        self.assertEqual(sorted(p.name for p in self.out.glob("*.html")),
                         ["acme.html", "beta.html", "gamma.html", "index.html"])

    def test_every_page_is_noindex(self):
        for p in self.out.glob("*.html"):
            self.assertIn('<meta name="robots" content="noindex">', p.read_text(), p.name)

    def test_text_is_escaped(self):
        acme = self.read("acme.html")
        self.assertIn("Acme &lt;b&gt;&amp; Sons&lt;/b&gt;", acme)
        self.assertNotIn("<script>", acme)
        self.assertIn("Acme &lt;b&gt;", self.read("index.html"))

    def test_notes_and_birth_dates_are_left_out(self):
        acme = self.read("acme.html")
        for private in ("PRIVATE NOTE", "SECRET", "1950-01-01"):
            self.assertNotIn(private, acme)

    def test_links_in_both_directions_with_evidence_status(self):
        acme = self.read("acme.html")
        self.assertIn('<a href="beta.html">Beta Fund</a>', acme)
        self.assertIn('<a href="gamma.html">Gamma</a>', acme)       # gamma listed the link, acme did not
        self.assertEqual(acme.count("no document cited"), 1)          # acme-gamma only
        self.assertIn("financial", acme)

    def test_documents_and_unregistered_citations(self):
        acme = self.read("acme.html")
        self.assertIn("A filing", acme)
        self.assertIn("not a registered document", acme)             # DOC-9
        self.assertIn("None yet.", self.read("beta.html"))

    def test_flow_shows_who_was_paid(self):
        gamma = self.read("gamma.html")
        self.assertIn("A class", gamma)
        self.assertIn("recorded under", gamma)

    def test_stale_pages_are_removed(self):
        (self.out / "gone.html").write_text("old")
        entity_pages.build(self.data, self.out)
        self.assertFalse((self.out / "gone.html").exists())

    def test_unsafe_id_is_refused(self):
        g = json.loads((self.data / "graph.json").read_text())
        g["nodes"].append({"id": "../x", "name": "X", "cluster": "c", "types": []})
        (self.data / "graph.json").write_text(json.dumps(g))
        with self.assertRaises(SystemExit):
            entity_pages.build(self.data, self.out)


if __name__ == "__main__":
    unittest.main()
