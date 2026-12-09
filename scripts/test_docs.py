"""Tests for the document registry (ticket 28): cd scripts && python3 -m unittest test_docs

Simulates two generators that cite the same EFTA ID: an Oversight-style
generator that owns a full stub, and duggan_sweep.py. With scripts/_docs.py
the second one writes only `mentions` and `cue vet` passes, in either run
order; without it the stubs conflict (negative control).
"""
import json
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _docs  # noqa: E402
import duggan_sweep  # noqa: E402

ID = "EFTA00000001"
OTHER_FILE = "other_documents.cue"
DUGGAN_FILE = duggan_sweep.GENERATED_DOCUMENTS_FILE.name
# duggan_evidence.cue shape: entity -> evidence -> {doc_id: strength}
EVIDENCE = {
    "alpha": {"evidence": {ID: "email", "EFTA00000002": "documentary"}},
    "beta": {"evidence": {ID: "documentary"}},
}


def other_generator(repo, owns=True):
    """An Oversight-style generator: a full stub for ID unless another file owns it."""
    foreign = _docs.owned_elsewhere(OTHER_FILE, repo=repo)
    stub = _docs.stub_or_mentions(ID, {
        "description": "EFTA document cited in a committee report",
        "doc_type": "efta_release",
        "source": "DOJ EFTA via a committee report",
        "mentions": ["gamma"],
    }, foreign if owns else set())
    fields = [f"{k}: {json.dumps(v)}" for k, v in stub.items() if k != "mentions"]
    fields.append("mentions: {" + ", ".join(f"{m}: true" for m in stub["mentions"]) + "}")
    (repo / OTHER_FILE).write_text(
        f"package creeps\n\ndocuments: {{\n\t\"{ID}\": {{{', '.join(fields)}}}\n}}\n")


def duggan_generator(repo, use_registry=True):
    """duggan_sweep.py's stub builder and renderer, on the fixture evidence."""
    foreign = _docs.owned_elsewhere(DUGGAN_FILE, repo=repo) if use_registry else set()
    stubs, foreign = duggan_sweep.build_document_stubs(foreign=foreign, evidence=EVIDENCE)
    (repo / DUGGAN_FILE).write_text(duggan_sweep.render_documents_cue(stubs, foreign))


def cue_vet(repo):
    files = sorted(p.name for p in repo.glob("*.cue"))
    return subprocess.run(_docs._cue_cmd() + ["vet", *files], cwd=repo,
                          capture_output=True, text=True)


class TwoGenerators(unittest.TestCase):
    def setUp(self):
        self.repo = Path(tempfile.mkdtemp(prefix="test_docs-"))
        self.addCleanup(shutil.rmtree, self.repo)

    def assert_clean(self):
        vet = cue_vet(self.repo)
        self.assertEqual(vet.returncode, 0, vet.stderr)
        reg = _docs.load_registry(self.repo)
        self.assertEqual(_docs.conflicts(reg), [])
        self.assertEqual(_docs.owners(reg)[ID], {OTHER_FILE})
        # Both generators' mentions reach the merged document.
        merged = subprocess.run(_docs._cue_cmd() + ["export", "-e", f'documents."{ID}".mentions',
                                                    *sorted(p.name for p in self.repo.glob("*.cue"))],
                                cwd=self.repo, check=True, capture_output=True, text=True)
        self.assertEqual(json.loads(merged.stdout),
                         {"alpha": True, "beta": True, "gamma": True})

    def test_owner_first_then_duggan(self):
        other_generator(self.repo)
        duggan_generator(self.repo)
        text = (self.repo / DUGGAN_FILE).read_text()
        self.assertIn(f'"{ID}": {{mentions: {{alpha: true, beta: true}}}}', text)
        self.assertIn('"EFTA00000002": {description:', text)  # unowned ID: full stub
        self.assert_clean()

    def test_reruns_are_stable(self):
        other_generator(self.repo)
        duggan_generator(self.repo)
        before = {p.name: p.read_text() for p in self.repo.glob("*.cue")}
        other_generator(self.repo)  # duggan's mentions-only entry is not ownership
        duggan_generator(self.repo)
        self.assertEqual({p.name: p.read_text() for p in self.repo.glob("*.cue")}, before)
        self.assert_clean()

    def test_duggan_first_then_owner_rerun(self):
        # duggan owns ID until the other generator registers it; then duggan
        # reruns and steps back to mentions only.
        duggan_generator(self.repo)
        other_generator(self.repo, owns=False)  # the stub that would conflict
        self.assertNotEqual(cue_vet(self.repo).returncode, 0)
        duggan_generator(self.repo)
        self.assert_clean()

    def test_without_registry_stubs_conflict(self):
        other_generator(self.repo)
        duggan_generator(self.repo, use_registry=False)
        self.assertNotEqual(cue_vet(self.repo).returncode, 0)
        fields = {f for _d, f, _v in _docs.conflicts(_docs.load_registry(self.repo))}
        self.assertEqual(fields, {"description", "doc_type", "source"})


class Adr010(unittest.TestCase):
    def test_one_short_line_of_document_text(self):
        hits = {"x": {"top_results": [
            {"efta_id": ID, "snippet": "\n  From: J. Epstein  \nTo: someone\n" + "body " * 80},
            {"efta_id": "EFTA00000002", "snippet": "word " * 80},
            {"efta_id": "not-an-efta-id", "snippet": "ignored"},
        ]}}
        descs = duggan_sweep._description_from_hits(hits)
        self.assertEqual(descs[ID], "From: J. Epstein")
        self.assertLessEqual(len(descs["EFTA00000002"]), duggan_sweep.DESCRIPTION_MAX)
        self.assertNotIn("\n", descs["EFTA00000002"])
        self.assertEqual(set(descs), {ID, "EFTA00000002"})

    def test_limit_is_120(self):
        self.assertLessEqual(duggan_sweep.DESCRIPTION_MAX, 120)


class Repo(unittest.TestCase):
    def test_no_conflicts_or_double_owners(self):
        reg = _docs.load_registry()
        self.assertEqual(_docs.conflicts(reg), [])
        self.assertEqual({d: f for d, f in _docs.owners(reg).items() if len(f) > 1}, {})


if __name__ == "__main__":
    unittest.main()
