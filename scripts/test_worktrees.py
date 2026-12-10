"""Ticket 68: scripts/worktrees.py on a throwaway repo.

Run: cd scripts && python3 -m unittest test_worktrees
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "worktrees.py"
ENV = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
           GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")


def git(cwd, *args):
    r = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, env=ENV)
    if r.returncode:
        raise AssertionError(f"git {args}: {r.stderr}")
    return r.stdout


class Worktrees(unittest.TestCase):
    def setUp(self):
        t = pathlib.Path(tempfile.mkdtemp(prefix="test_wt-"))
        self.addCleanup(shutil.rmtree, t)
        remote = t / "forgejo.git"
        git(t, "init", "-q", "--bare", "--initial-branch=main", str(remote))
        self.main = t / "main"
        git(t, "init", "-q", "--initial-branch=main", str(self.main))
        (self.main / "f").write_text("x\n")
        git(self.main, "add", "-A")
        git(self.main, "commit", "-q", "-m", "seed")
        git(self.main, "remote", "add", "forgejo", str(remote))
        git(self.main, "push", "-q", "forgejo", "main")
        self.t = t
        target = t / "cache-root"
        target.mkdir()
        for name in ("done", "linked", "dirty", "unpushed", "locked"):
            git(self.main, "worktree", "add", "-q", "--detach", str(t / name))
        (t / "linked/.cache").symlink_to(target)
        (t / "dirty/notes.txt").write_text("work\n")
        (t / "unpushed/f").write_text("y\n")
        git(t / "unpushed", "commit", "-q", "-am", "local")
        git(self.main, "worktree", "lock", "--reason", "session x", str(t / "locked"))

    def run_wt(self, *args):
        return subprocess.run([sys.executable, "-I", str(SCRIPT), *args], cwd=self.main,
                              capture_output=True, text=True, env=ENV)

    def test_report_groups(self):
        out = self.run_wt().stdout
        self.assertIn("summary: done 2, locked 1, dirty 1, unpushed 1, open 0", out)
        self.assertIn("session x", out)

    def test_prune_removes_done_only_and_keeps_link_target(self):
        r = self.run_wt("--prune", "--yes")
        self.assertEqual(r.returncode, 0, r.stderr)
        for name in ("done", "linked"):
            self.assertFalse((self.t / name).exists())
        for name in ("dirty", "unpushed", "locked"):
            self.assertTrue((self.t / name).exists())
        self.assertTrue((self.t / "cache-root").is_dir())

    def test_prune_without_terminal_or_yes_refuses(self):
        r = self.run_wt("--prune")
        self.assertEqual(r.returncode, 1)
        self.assertTrue((self.t / "done").exists())


if __name__ == "__main__":
    unittest.main()
