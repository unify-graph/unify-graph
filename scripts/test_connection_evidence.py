"""connection_evidence.py (ticket 76): cd scripts && python3 -m unittest test_connection_evidence

Pure-function tests run on synthetic entities and documents. One CUE-level
test copies the package to a temp dir, accepts a candidate there, runs
--apply's steps and checks that `cue vet` passes, the citation lands with the
doc_type's strength, and `confidence` is unchanged. Nothing in the repository
is written.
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
import connection_evidence as ce  # noqa: E402

DOCS = {
    "D-court": {"doc_type": "court_filing", "duggan": False, "mentions": ["alpha", "beta", "gamma"]},
    "D-dep": {"doc_type": "deposition", "duggan": False, "mentions": ["alpha", "beta"]},
    "E-1": {"doc_type": "efta_release", "duggan": False, "mentions": ["alpha", "beta"]},
    "E-0": {"doc_type": "efta_release", "duggan": True, "mentions": ["alpha", "beta"]},
    "D-other": {"doc_type": "financial_record", "duggan": False, "mentions": ["alpha", "gamma"]},
}
ENTITIES = {
    "alpha": {"connections": {"beta": True}, "details": {}},
    "beta": {"connections": {"alpha": True}, "details": {"alpha": {"D-dep": True}}},
    "gamma": {"connections": {}, "details": {}},
    "delta": {"connections": {"alpha": True}, "details": {}},
}


def cands(review, a, b):
    return [(c["doc_id"], c["decision"]) for c in review[a][b]]


class Propose(unittest.TestCase):
    def test_ranked_by_doc_type_duggan_last(self):
        r = ce.propose([["beta", "alpha"]], DOCS, {})
        self.assertEqual([d for d, _ in cands(r, "alpha", "beta")],
                         ["D-court", "D-dep", "E-1", "E-0"])
        self.assertTrue(all(dec == "pending" for _, dec in cands(r, "alpha", "beta")))

    def test_no_candidates_listed_empty(self):
        r = ce.propose([["beta", "delta"]], DOCS, {})
        self.assertEqual(r["beta"]["delta"], [])

    def test_decisions_kept_and_pair_kept_after_evidence(self):
        old = {"alpha": {"beta": [{"doc_id": "D-court", "doc_type": "court_filing", "decision": "accept"},
                                  {"doc_id": "E-1", "doc_type": "efta_release", "decision": "reject"},
                                  {"doc_id": "D-dep", "doc_type": "deposition", "decision": "pending"}]},
               "alpha2": {"x": [{"doc_id": "D-dep", "doc_type": "deposition", "decision": "pending"}]}}
        r = ce.propose([], DOCS, old)  # alpha/beta no longer unevidenced
        self.assertEqual(dict(cands(r, "alpha", "beta"))["D-court"], "accept")
        self.assertEqual(dict(cands(r, "alpha", "beta"))["E-1"], "reject")
        self.assertEqual(dict(cands(r, "alpha", "beta"))["D-dep"], "pending")
        self.assertNotIn("alpha2", r)  # pending-only pair that gained evidence is dropped

    def test_render_is_stable(self):
        r = ce.propose([["alpha", "beta"], ["alpha", "gamma"]], DOCS, {})
        self.assertEqual(ce.render(r, {}), ce.render(ce.propose([["gamma", "alpha"], ["beta", "alpha"]], DOCS, {}), {}))


class Apply(unittest.TestCase):
    def review(self, **decisions):
        r = ce.propose([["alpha", "beta"], ["alpha", "delta"], ["alpha", "gamma"]], DOCS, {})
        for (a, b), cs in [(("alpha", "beta"), r["alpha"]["beta"]), (("alpha", "delta"), r["alpha"]["delta"]),
                           (("alpha", "gamma"), r["alpha"]["gamma"])]:
            for c in cs:
                c["decision"] = decisions.get(f"{a}/{b}/{c['doc_id']}", "pending")
        return r

    def test_only_accept_applied_with_strength(self):
        r = self.review(**{"alpha/beta/D-court": "accept", "alpha/beta/E-1": "reject"})
        applied, skipped = ce.apply(r, ENTITIES, {})
        # beta already has a detail for alpha, so the citation goes there.
        self.assertEqual(applied, {"beta": {"alpha": {"D-court": "court_filing"}}})
        self.assertEqual(skipped, [])

    def test_existing_key_skipped(self):
        r = self.review(**{"alpha/beta/D-dep": "accept"})
        applied, skipped = ce.apply(r, ENTITIES, {})
        self.assertEqual(applied, {})
        self.assertEqual(len(skipped), 1)

    def test_own_key_not_counted_as_existing(self):
        ents = json.loads(json.dumps(ENTITIES))
        ents["beta"]["details"]["alpha"]["D-court"] = "court_filing"  # added by the overlay itself
        r = self.review(**{"alpha/beta/D-court": "accept"})
        applied, _ = ce.apply(r, ents, {"beta": {"alpha": {"D-court": "court_filing"}}})
        self.assertEqual(applied, {"beta": {"alpha": {"D-court": "court_filing"}}})

    def test_direction_follows_connections(self):
        # only delta lists alpha
        r = self.review(**{"alpha/delta/D-court": "accept"})
        r["alpha"]["delta"] = [{"doc_id": "E-1", "doc_type": "efta_release", "decision": "accept"}]
        applied, _ = ce.apply(r, ENTITIES, {})
        self.assertEqual(applied, {"delta": {"alpha": {"E-1": "documentary"}}})

    def test_no_connection_skipped(self):
        r = self.review(**{"alpha/gamma/D-court": "accept"})
        applied, skipped = ce.apply(r, ENTITIES, {})
        self.assertEqual(applied, {})
        self.assertIn("no connection", skipped[0])

    def test_strength_covers_every_rank(self):
        self.assertEqual(set(ce.RANK), set(ce.STRENGTH))


class CueApply(unittest.TestCase):
    """An accepted candidate in a temp copy of the package: vet passes, the
    citation is merged with the mapped strength, confidence unchanged."""

    def setUp(self):
        self.repo = Path(tempfile.mkdtemp(prefix="test_connection_evidence-"))
        self.addCleanup(shutil.rmtree, self.repo)
        for p in _docs.REPO_ROOT.glob("*.cue"):
            shutil.copy2(p, self.repo / p.name)
        shutil.copytree(_docs.REPO_ROOT / "cue.mod", self.repo / "cue.mod", symlinks=True)

    def export(self, expr):
        out = subprocess.run(_docs._cue_cmd() + ["export", "-e", expr, "."], cwd=self.repo,
                             capture_output=True, text=True)
        self.assertEqual(out.returncode, 0, out.stderr)
        return json.loads(out.stdout)

    def test_accept_then_apply(self):
        d = ce.load(self.repo)
        review = ce.propose(d["U"], d["D"], d["R"])
        # first undecided pair, in sorted order, where some direction already has
        # a hand-written detail (not one created by connection_evidence_applied)
        pick = None
        for a in sorted(review):
            for b in sorted(review[a]):
                if not review[a][b] or any(c["decision"] != "pending" for c in review[a][b]):
                    continue
                for x, y in ((a, b), (b, a)):
                    if (y in d["E"][x]["connections"] and y in d["E"][x]["details"]
                            and y not in d["A"].get(x, {})):
                        pick = (a, b, x, y)
                        break
                if pick:
                    break
            if pick:
                break
        self.assertIsNotNone(pick, "no pair with an existing detail and a candidate")
        a, b, x, y = pick
        cand = review[a][b][0]
        cand["decision"] = "accept"
        before = self.export(f"entities.{x}.connection_details.{y}.confidence")
        path = self.repo / ce.REVIEW_FILE
        path.write_text(ce.render(review, {}), encoding="utf-8")

        d = ce.load(self.repo)
        applied, _ = ce.apply(d["R"], d["E"], d["A"])
        path.write_text(ce.render(d["R"], applied), encoding="utf-8")
        vet = subprocess.run(_docs._cue_cmd() + ["vet", "./..."], cwd=self.repo,
                             capture_output=True, text=True)
        self.assertEqual(vet.returncode, 0, vet.stderr)
        ev = self.export(f"entities.{x}.connection_details.{y}.evidence")
        self.assertEqual(ev[cand["doc_id"]], ce.STRENGTH[cand["doc_type"]])
        self.assertEqual(self.export(f"entities.{x}.connection_details.{y}.confidence"), before)
        # second --apply is a no-op
        d = ce.load(self.repo)
        again, _ = ce.apply(d["R"], d["E"], d["A"])
        self.assertEqual(ce.render(d["R"], again), path.read_text(encoding="utf-8"))
        # the pair is no longer unevidenced, but --propose keeps it for its decision
        self.assertNotIn([a, b], d["U"])
        self.assertEqual(ce.propose(d["U"], d["D"], d["R"])[a][b][0]["decision"], "accept")

    def test_applied_without_connection_fails_vet(self):
        (self.repo / "zz_plant.cue").write_text(
            'package creeps\n\nconnection_evidence_applied: epstein: zz_nobody: {"x": "documentary"}\n')
        vet = subprocess.run(_docs._cue_cmd() + ["vet", "./..."], cwd=self.repo,
                             capture_output=True, text=True)
        self.assertNotEqual(vet.returncode, 0)

    def test_unregistered_candidate_fails_vet(self):
        (self.repo / "zz_plant.cue").write_text(
            'package creeps\n\nconnection_evidence_review: epstein: zz_nobody: '
            '[{doc_id: "ZZ-not-registered", doc_type: "report", decision: "pending"}]\n')
        vet = subprocess.run(_docs._cue_cmd() + ["vet", "./..."], cwd=self.repo,
                             capture_output=True, text=True)
        self.assertNotEqual(vet.returncode, 0)
        self.assertIn("not a registered document", vet.stderr)


if __name__ == "__main__":
    unittest.main()
