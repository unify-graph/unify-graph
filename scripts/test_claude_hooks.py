"""Claude Code hooks in .claude/hooks (ticket 96): the read guard and the post-edit cue vet."""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GUARD = ROOT / ".claude" / "hooks" / "guard_reads.py"
VET = ROOT / ".claude" / "hooks" / "cue_vet.sh"


def run_guard(tool, **tool_input):
    payload = json.dumps({"tool_name": tool, "tool_input": tool_input})
    return subprocess.run([sys.executable, "-I", str(GUARD)], input=payload,
                          capture_output=True, text=True)


class ReadGuard(unittest.TestCase):
    def assertBlocked(self, r, word):
        self.assertEqual(r.returncode, 2, r.stderr)
        self.assertIn(word, r.stderr)

    def assertAllowed(self, r):
        self.assertEqual(r.returncode, 0, r.stderr)

    def test_read_candidates_blocked(self):
        for p in ("/repo/.kb/candidates.cue", "/repo/.kb/candidates.local.cue", ".kb/candidates.cue"):
            with self.subTest(p=p):
                self.assertBlocked(run_guard("Read", file_path=p), "just candidate")

    def test_read_large_json_blocked(self):
        for p in ("/repo/discovery.json", "/repo/discovery2.json", "/repo/graph.json", "/repo/report.json",
                  "/repo/insights.json", "/repo/analysis_export.json", "/repo/scripts/fec_results.json"):
            with self.subTest(p=p):
                self.assertBlocked(run_guard("Read", file_path=p), "head -c 500")

    def test_read_other_files_allowed(self):
        for p in ("/repo/.kb/sources.cue", "/repo/site/data/graph_meta.json", "/repo/candidates.md",
                  "/repo/scripts/candidate_lookup.py"):
            with self.subTest(p=p):
                self.assertAllowed(run_guard("Read", file_path=p))

    def test_grep_targeting_candidates_blocked(self):
        self.assertBlocked(run_guard("Grep", pattern="x", path="/repo/.kb/candidates.local.cue"), "just candidate")
        self.assertBlocked(run_guard("Grep", pattern="x", glob="candidates*.cue"), "just candidate")
        self.assertBlocked(run_guard("Grep", pattern="x", path="/repo/.kb"), "just candidate")
        self.assertBlocked(run_guard("Grep", pattern="x", glob="*.json"), "head -c 500")
        self.assertAllowed(run_guard("Grep", pattern="x", path="/repo/.kb", glob="sources.cue"))
        self.assertAllowed(run_guard("Grep", pattern="x", path="/repo/scripts", glob="*.py"))
        self.assertAllowed(run_guard("Grep", pattern="x", path="/repo/scripts"))

    def test_bash(self):
        blocked = ["cat .kb/candidates.cue", "grep -n foo .kb/candidates.local.cue",
                   "jq '.nodes' graph.json", "head -50 report.json", "python3 -c 'print(open(\"insights.json\").read())'",
                   "tail scripts/sec_results.json"]
        allowed = ["just candidate abc123", "head -c 500 discovery.json", "head --bytes=500 graph.json",
                   "git add .kb/candidates.cue", "mise exec -- cue vet ./...", "ls -la", "cat README.md"]
        for c in blocked:
            with self.subTest(c=c):
                self.assertEqual(run_guard("Bash", command=c).returncode, 2)
        for c in allowed:
            with self.subTest(c=c):
                self.assertAllowed(run_guard("Bash", command=c))

    def test_other_tools_and_bad_payload_pass(self):
        self.assertAllowed(run_guard("Edit", file_path="/repo/.kb/candidates.cue"))
        r = subprocess.run([sys.executable, "-I", str(GUARD)], input="not json", capture_output=True, text=True)
        self.assertEqual(r.returncode, 0)


@unittest.skipUnless(shutil.which("mise") or shutil.which("cue"), "cue not available")
class CueVetHook(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        (self.tmp / "cue.mod").mkdir()
        (self.tmp / "cue.mod" / "module.cue").write_text('module: "example.com/t"\nlanguage: version: "v0.9.0"\n')

    def run_hook(self, file_path):
        env = dict(os.environ, CLAUDE_PROJECT_DIR=str(self.tmp))
        if not shutil.which("mise"):   # CI installs cue directly; give the hook a mise that passes through
            shim = self.tmp / "bin"
            shim.mkdir()
            (shim / "mise").write_text('#!/bin/sh\n[ "$1" = exec ] && shift && [ "$1" = -- ] && shift\nexec "$@"\n')
            (shim / "mise").chmod(0o755)
            env["PATH"] = f"{shim}:{env['PATH']}"
        payload = json.dumps({"tool_name": "Edit", "tool_input": {"file_path": str(file_path)}})
        return subprocess.run(["bash", str(VET)], input=payload, capture_output=True, text=True,
                              env=env, cwd=self.tmp)

    def test_valid_cue_passes(self):
        f = self.tmp / "a.cue"
        f.write_text("package t\nx: 1\n")
        self.assertEqual(self.run_hook(f).returncode, 0)

    def test_conflicting_cue_fails_with_errors(self):
        f = self.tmp / "a.cue"
        f.write_text("package t\nx: 1\nx: 2\n")
        r = self.run_hook(f)
        self.assertEqual(r.returncode, 2)
        self.assertIn("cue vet ./... failed", r.stderr)

    def test_non_cue_file_skipped(self):
        f = self.tmp / "a.cue"
        f.write_text("package t\nx: 1\nx: 2\n")   # broken, but the edit was to another file
        self.assertEqual(self.run_hook(self.tmp / "notes.md").returncode, 0)


if __name__ == "__main__":
    unittest.main()
