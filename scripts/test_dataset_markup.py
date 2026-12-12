"""Tests for scripts/dataset_markup.py (ticket 71): cd scripts && python3 -m unittest test_dataset_markup"""
import pathlib
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import dataset_markup as dm  # noqa: E402

CITATION = 'title: "x"\nversion: "2026.12.10"\ndate-released: 2026-12-10\n'

HTML = """<html><head>
<script type="application/ld+json">
{
  "@context": "https://schema.org",
  "@type": "Dataset",
  "name": "Test dataset",
  "description": "A test dataset description.",
  "url": "https://unify-graph.github.io/unify-graph/",
  "keywords": ["a", "b"]
}
</script>
</head><body></body></html>
"""

FILES = ["context.jsonld", "graph.json", "graph.toon"]


def jsonld(html):
    return dm.extract(html)[1]


class DatasetMarkup(unittest.TestCase):
    def setUp(self):
        self.fixed = dm.render(HTML, FILES, CITATION)

    def test_unfixed_markup_fails(self):
        p = dm.problems(HTML, FILES, CITATION)
        self.assertTrue(any("graph.json is not in the Dataset distribution" in x for x in p), p)

    def test_fixed_markup_passes(self):
        self.assertEqual(dm.problems(self.fixed, FILES, CITATION), [])

    def test_fix_is_idempotent(self):
        self.assertEqual(dm.render(self.fixed, FILES, CITATION), self.fixed)

    def test_required_fields(self):
        d = jsonld(self.fixed)
        self.assertEqual(d["@type"], "Dataset")
        self.assertEqual(d["license"], "https://creativecommons.org/licenses/by/4.0/")
        self.assertEqual(d["version"], "2026.12.10")
        self.assertEqual(d["dateModified"], "2026-12-10")
        self.assertIs(d["isAccessibleForFree"], True)
        self.assertEqual(d["creator"], {"@type": "Organization", "name": "unify-graph",
                                        "url": "https://github.com/unify-graph/unify-graph"})
        zips = [x for x in d["distribution"] if x["encodingFormat"] == "application/zip"]
        self.assertEqual(len(zips), 1)
        self.assertEqual(zips[0]["contentUrl"],
                         "https://github.com/unify-graph/unify-graph/releases/download/"
                         "data-2026.12.10/unify-graph-data-2026.12.10.zip")
        for x in d["distribution"]:
            self.assertEqual(x["@type"], "DataDownload")
            for key in ("name", "encodingFormat", "contentUrl"):
                self.assertTrue(x.get(key), (key, x))

    def test_variable_measured(self):
        d = jsonld(self.fixed)
        names = [v["name"] for v in d["variableMeasured"]]
        self.assertIn("degree", names)
        for v in d["variableMeasured"]:
            self.assertEqual(v["@type"], "PropertyValue")
            self.assertTrue(v["description"], v)
            self.assertTrue(v["propertyID"].startswith("https://unify-graph.github.io/schema/"), v)

    def test_other_fields_kept(self):
        d = jsonld(self.fixed)
        self.assertEqual(d["name"], "Test dataset")
        self.assertEqual(d["keywords"], ["a", "b"])

    def test_file_missing_from_markup_fails(self):
        p = dm.problems(self.fixed, FILES + ["networkx.json"], CITATION)
        self.assertIn("site/data/networkx.json is not in the Dataset distribution", p)

    def test_listed_file_not_built_fails(self):
        p = dm.problems(self.fixed, ["graph.json", "graph.toon"], CITATION)
        self.assertIn("distribution lists context.jsonld, which site/data does not have", p)

    def test_unknown_extension_fails(self):
        p = dm.problems(self.fixed, FILES + ["dump.csv"], CITATION)
        self.assertTrue(any("no media type" in x for x in p), p)
        with self.assertRaises(ValueError):
            dm.render(HTML, FILES + ["dump.csv"], CITATION)

    def test_new_release_makes_markup_stale(self):
        newer = CITATION.replace("2026.12.10", "2027.01.05").replace("2026-12-10", "2027-01-05")
        p = dm.problems(self.fixed, FILES, newer)
        self.assertTrue(any(x.startswith("version is stale") for x in p), p)
        self.assertTrue(any(x.startswith("dateModified is stale") for x in p), p)

    def test_wrong_license_or_creator_fails(self):
        for key, old, bad in (("license", "licenses/by/4.0/", "licenses/by-nc/4.0/"),
                              ("creator", '"Organization"', '"Person"')):
            with self.subTest(key=key):
                self.assertIn(old, self.fixed)
                p = dm.problems(self.fixed.replace(old, bad, 1), FILES, CITATION)
                self.assertTrue(any(x.startswith(f"{key} is stale") for x in p), p)

    def test_invalid_json_fails(self):
        p = dm.problems(HTML.replace('"keywords"', 'keywords'), FILES, CITATION)
        self.assertTrue(p and "does not parse" in p[0], p)

    def test_missing_release_in_citation_fails(self):
        p = dm.problems(self.fixed, FILES, 'title: "x"\n')
        self.assertTrue(p and "version" in p[0], p)

    def test_main_check_and_fix(self):
        tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, tmp)
        data = tmp / "data"
        data.mkdir()
        for f in FILES:
            (data / f).write_text("{}")
        index, cff = tmp / "index.html", tmp / "CITATION.cff"
        index.write_text(HTML)
        cff.write_text(CITATION)
        argv = ["--index", str(index), "--data-dir", str(data), "--citation", str(cff)]
        self.assertEqual(dm.main(argv), 1)
        self.assertEqual(dm.main(argv + ["--fix"]), 0)
        self.assertEqual(dm.main(argv), 0)
        (data / "report.json").write_text("{}")
        self.assertEqual(dm.main(argv), 1)

    def test_main_empty_data_dir_fails(self):
        tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, tmp)
        (tmp / "index.html").write_text(HTML)
        (tmp / "CITATION.cff").write_text(CITATION)
        self.assertEqual(dm.main(["--index", str(tmp / "index.html"), "--data-dir", str(tmp / "nope"),
                                  "--citation", str(tmp / "CITATION.cff")]), 1)


if __name__ == "__main__":
    unittest.main()
