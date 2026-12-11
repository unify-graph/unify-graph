"""Tests for scripts/start_ticket.py (ticket 83), on throwaway repos.
cd scripts && python3 -m unittest test_start_ticket
The claim step is stubbed; claim_ticket.py has its own tests."""
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from contextlib import redirect_stdout
import io

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import start_ticket  # noqa: E402

ENV = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
           GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")


def git(cwd, *a):
    return subprocess.run(["git", *a], cwd=cwd, check=True, capture_output=True, text=True, env=ENV).stdout


class Ok:
    returncode = 0


class StartTest(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        remote = self.tmp / "forgejo.git"
        git(self.tmp, "init", "-q", "--bare", "--initial-branch=main", str(remote))
        self.repo = self.tmp / "repo"
        git(self.tmp, "init", "-q", "--initial-branch=main", str(self.repo))
        (self.repo / "a").write_text("a\n")
        issues = self.repo / "docs/tasks/feat/issues"
        issues.mkdir(parents=True)
        (issues / "07-thing.md").write_text("# 07 — Thing\n\nType: task\nStatus: ready-for-agent\n")
        (self.repo / "docs/tasks/feat/README.md").write_text("# feat\n")
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-q", "-m", "a")
        git(self.repo, "remote", "add", "forgejo", str(remote))
        git(self.repo, "push", "-q", "forgejo", "main")
        self.claims = []
        # a reservation of 08 under sess-a on the claims branch (as `claim_ticket.py new` writes it)
        blob = subprocess.run(["git", "hash-object", "-w", "--stdin"], cwd=self.repo, input=
                              "Slug: fresh-idea\nTitle: Fresh idea\nReserved-by: sess-a (2026-12-10)\n",
                              capture_output=True, text=True, check=True).stdout.strip()
        sub = subprocess.run(["git", "mktree"], cwd=self.repo, input=f"100644 blob {blob}\t08\n",
                             capture_output=True, text=True, check=True).stdout.strip()
        mid = subprocess.run(["git", "mktree"], cwd=self.repo, input=f"040000 tree {sub}\treserved\n",
                             capture_output=True, text=True, check=True).stdout.strip()
        top = subprocess.run(["git", "mktree"], cwd=self.repo, input=f"040000 tree {mid}\tfeat\n",
                             capture_output=True, text=True, check=True).stdout.strip()
        c = subprocess.run(["git", "commit-tree", top, "-m", "reserve 08"], cwd=self.repo, env=ENV,
                           capture_output=True, text=True, check=True).stdout.strip()
        git(self.repo, "push", "-q", "forgejo", f"{c}:refs/heads/claims")

    def run_start(self, *args):
        def fake(cmd, cwd=None):
            self.claims.append(cmd)
            return Ok()
        with redirect_stdout(io.StringIO()):
            return start_ticket.main(list(args) + ["--no-setup"], run=fake, cwd=self.repo)

    def test_creates_and_locks(self):
        with unittest.mock.patch.dict(os.environ, {"CLAIM_AS": "sess-a"}):
            self.assertEqual(self.run_start("7", "thing"), 0)
        wt = self.repo / ".claude/worktrees/t07"
        self.assertTrue(wt.is_dir())
        self.assertIn("ticket/07-thing", git(wt, "branch", "--show-current"))
        self.assertIn("locked ticket 7 (sess-a)", git(self.repo, "worktree", "list", "--porcelain"))
        self.assertEqual(len(self.claims), 1)

    def test_slug_defaults_to_ticket_file(self):
        self.assertEqual(self.run_start("7"), 0)
        self.assertIn("ticket/07-thing", git(self.repo / ".claude/worktrees/t07", "branch", "--show-current"))

    def test_refuses_existing_worktree(self):
        self.run_start("7")
        with self.assertRaises(SystemExit) as e:
            self.run_start("7")
        self.assertIn("exists", str(e.exception.code))
        self.assertEqual(len(self.claims), 1)   # no second claim attempt

    def test_refuses_lock_elsewhere(self):
        other = self.tmp / "elsewhere"
        git(self.repo, "worktree", "add", "-q", "-b", "x", str(other))
        git(self.repo, "worktree", "lock", "--reason", "ticket 7 (sess-b)", str(other))
        with self.assertRaises(SystemExit) as e:
            self.run_start("7")
        self.assertIn("locked", str(e.exception.code))
        self.assertEqual(self.claims, [])

    def test_reserved_ticket_starts_without_claim_and_gets_stub(self):
        with unittest.mock.patch.dict(os.environ, {"CLAIM_AS": "sess-a"}):
            self.assertEqual(self.run_start("8"), 0)
        wt = self.repo / ".claude/worktrees/t08"
        self.assertIn("ticket/08-fresh-idea", git(wt, "branch", "--show-current"))
        stub = (wt / "docs/tasks/feat/issues/08-fresh-idea.md").read_text()
        self.assertIn("# 08 — Fresh idea", stub)
        self.assertEqual(self.claims, [])     # the reservation is the claim
        self.assertFalse((self.repo / "docs/tasks/feat/issues/08-fresh-idea.md").exists())

    def test_reserved_by_someone_else_refused(self):
        with unittest.mock.patch.dict(os.environ, {"CLAIM_AS": "sess-b"}):
            with self.assertRaises(SystemExit) as e:
                self.run_start("8")
        self.assertIn("reserved by sess-a", str(e.exception.code))
        self.assertFalse((self.repo / ".claude/worktrees/t08").exists())

    def test_unknown_ticket_refused(self):
        with self.assertRaises(SystemExit) as e:
            self.run_start("9")
        self.assertIn("not reserved", str(e.exception.code))


if __name__ == "__main__":
    unittest.main()
