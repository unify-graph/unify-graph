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
        git(self.repo, "add", "a")
        git(self.repo, "commit", "-q", "-m", "a")
        git(self.repo, "remote", "add", "forgejo", str(remote))
        git(self.repo, "push", "-q", "forgejo", "main")
        self.claims = []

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


if __name__ == "__main__":
    unittest.main()
