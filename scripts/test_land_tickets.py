"""Tests for scripts/land_tickets.sh on throwaway repos (no network, no real rules).

Run: cd scripts && python3 -m unittest test_land_tickets
"""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / "land_tickets.sh"
TERM = "zz-synthetic-private-term-zz"


def run(cmd, cwd, env=None, check=True):
    return subprocess.run(cmd, cwd=cwd, env=env, capture_output=True, text=True, check=check)


class LandTicketsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        root = Path(self.tmp.name)
        self.bare = root / "remote.git"
        self.work = root / "work"
        self.rules = root / "rules"
        self.rules.mkdir()
        (self.rules / "private-terms.txt").write_text(f"# synthetic\n{TERM}\n")
        git_env = {**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.invalid",
                   "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.invalid"}
        self.env = {**git_env, "LAND_TICKETS_REMOTE": "forgejo", "LAND_TICKETS_CHECK": "true",
                    "UNIFY_PUBLISH_RULES": str(self.rules)}
        run(["git", "init", "-q", "--bare", "--initial-branch=main", str(self.bare)], root)
        run(["git", "init", "-q", "--initial-branch=main", str(self.work)], root)
        self.git("remote", "add", "forgejo", str(self.bare))
        (self.work / "scripts").mkdir()
        (self.work / "scripts" / "code.py").write_text("print('code')\n")
        (self.work / "docs" / "tasks").mkdir(parents=True)
        (self.work / "docs" / "tasks" / "01-x.md").write_text("# 01\n")
        self.git("add", "-A")
        self.git("commit", "-qm", "base")
        self.git("push", "-q", "forgejo", "main")

    def tearDown(self):
        self.tmp.cleanup()

    def git(self, *args, check=True):
        return run(["git", *args], self.work, env=self.env, check=check)

    def branch(self, name, change):
        self.git("switch", "-q", "-c", name, "forgejo/main" if self.has_remote_main() else "main")
        change()
        self.git("add", "-A")
        self.git("commit", "-qm", name)
        self.git("push", "-q", "forgejo", name)
        self.git("switch", "-q", "main")

    def has_remote_main(self):
        self.git("fetch", "-q", "forgejo")
        return self.git("rev-parse", "-q", "--verify", "refs/remotes/forgejo/main", check=False).returncode == 0

    def land(self, name):
        return run(["bash", str(SCRIPT), name], self.work, env=self.env, check=False)

    def remote_main(self):
        return run(["git", "rev-parse", "main"], self.bare).stdout.strip()

    def test_lands_ticket_only_branch(self):
        self.branch("t-ok", lambda: (self.work / "docs/tasks/02-y.md").write_text("# 02\n"))
        before = self.remote_main()
        r = self.land("t-ok")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotEqual(self.remote_main(), before)

    def test_refuses_path_outside_docs_tasks(self):
        self.branch("t-out", lambda: (self.work / "scripts/code.py").write_text("print('changed')\n"))
        before = self.remote_main()
        r = self.land("t-out")
        self.assertEqual(r.returncode, 1)
        self.assertIn("outside docs/tasks/", r.stderr)
        self.assertEqual(self.remote_main(), before)

    def test_refuses_rename_from_code_into_docs_tasks(self):
        def mv():
            self.git("mv", "scripts/code.py", "docs/tasks/code.md")
        self.branch("t-mv", mv)
        before = self.remote_main()
        r = self.land("t-mv")
        self.assertEqual(r.returncode, 1, r.stderr)
        self.assertIn("scripts/code.py", r.stderr)
        self.assertEqual(self.remote_main(), before)

    def test_refuses_non_fast_forward(self):
        self.branch("t-nff", lambda: (self.work / "docs/tasks/03-z.md").write_text("# 03\n"))
        # main moves on after the branch was cut
        (self.work / "docs/tasks/04-w.md").write_text("# 04\n")
        self.git("add", "-A")
        self.git("commit", "-qm", "main moves")
        self.git("push", "-q", "forgejo", "main")
        before = self.remote_main()
        r = self.land("t-nff")
        self.assertEqual(r.returncode, 1)
        self.assertIn("does not fast-forward", r.stderr)
        self.assertEqual(self.remote_main(), before)

    def test_refuses_private_term(self):
        self.branch("t-term", lambda: (self.work / "docs/tasks/05-v.md").write_text(f"# 05\nsee {TERM}\n"))
        before = self.remote_main()
        r = self.land("t-term")
        self.assertEqual(r.returncode, 1)
        self.assertIn("private wording", r.stderr)
        self.assertNotIn(TERM, r.stderr)   # never prints the term
        self.assertEqual(self.remote_main(), before)

    def test_missing_wordlist_skips_check(self):
        (self.rules / "private-terms.txt").unlink()
        self.branch("t-norules", lambda: (self.work / "docs/tasks/06-u.md").write_text(f"# 06\n{TERM}\n"))
        r = self.land("t-norules")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("skipped", r.stderr)

    def test_refuses_failing_check(self):
        self.env["LAND_TICKETS_CHECK"] = "false"
        self.branch("t-check", lambda: (self.work / "docs/tasks/07-t.md").write_text("# 07\n"))
        before = self.remote_main()
        r = self.land("t-check")
        self.assertEqual(r.returncode, 1)
        self.assertIn("check failed", r.stderr)
        self.assertEqual(self.remote_main(), before)


if __name__ == "__main__":
    unittest.main()
