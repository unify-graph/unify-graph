"""Tests for scripts/claim_ticket.py (ticket 38), on throwaway git repos.

Each test builds a bare "forgejo" remote holding one feature's tickets and a
working clone. Claims are commits pushed straight to the remote's main, so the
tests read the remote, not the clone's files.
"""
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "claim_ticket.py"
ISSUES = "docs/tasks/feat/issues"


def git(cwd, *args, check=True):
    env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
               GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")
    r = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, env=env)
    if check and r.returncode:
        raise AssertionError(f"git {args} failed: {r.stderr}")
    return r.stdout.strip()


def ticket(num, status, extra=""):
    return (f"# {num} — Something\n\nType: task\nStatus: {status}\n{extra}Blocked by: —\n\n"
            f"## What\n\nDo it.\n")


class ClaimTest(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        self.remote = self.tmp / "forgejo.git"
        git(self.tmp, "init", "-q", "--bare", "--initial-branch=main", str(self.remote))
        seed = self.tmp / "seed"
        git(self.tmp, "init", "-q", "--initial-branch=main", str(seed))
        d = seed / ISSUES
        d.mkdir(parents=True)
        (d / "07-open.md").write_text(ticket("07", "ready-for-agent"))
        (d / "08-done.md").write_text(ticket("08", "done"))
        (d / "09-triage.md").write_text(ticket("09", "needs-triage"))
        git(seed, "add", "-A")
        git(seed, "commit", "-q", "-m", "seed")
        git(seed, "remote", "add", "forgejo", str(self.remote))
        git(seed, "push", "-q", "forgejo", "main")
        self.clone = self.tmp / "clone"
        git(self.tmp, "clone", "-q", "-o", "forgejo", str(self.remote), str(self.clone))

    def run_claim(self, *args, cwd=None):
        # CI runners have no git identity; claim commits need one (commit-tree).
        env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
                   GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")
        return subprocess.run([sys.executable, "-I", str(SCRIPT), *args], cwd=cwd or self.clone,
                              capture_output=True, text=True, env=env)

    def remote_file(self, name):
        return git(self.remote, "show", f"main:{ISSUES}/{name}")

    def test_claim_sets_status_and_claimant_on_remote(self):
        r = self.run_claim("claim", "07", "--by", "session-a")
        self.assertEqual(r.returncode, 0, r.stderr)
        t = self.remote_file("07-open.md")
        self.assertIn("Status: claimed", t)
        self.assertIn("Claimed-by: session-a", t)
        self.assertIn("ready-for-agent", t)  # previous status kept for release

    def test_second_claimant_is_refused(self):
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        r = self.run_claim("claim", "07", "--by", "session-b")
        self.assertEqual(r.returncode, 1)
        self.assertIn("session-a", r.stderr)

    def test_same_claimant_is_idempotent(self):
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        before = git(self.remote, "rev-parse", "main")
        r = self.run_claim("claim", "07", "--by", "session-a")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(git(self.remote, "rev-parse", "main"), before)

    def test_done_ticket_is_refused(self):
        r = self.run_claim("claim", "08", "--by", "session-a")
        self.assertEqual(r.returncode, 1)
        self.assertIn("done", r.stderr)

    def test_untriaged_ticket_is_refused(self):
        r = self.run_claim("claim", "09", "--by", "session-a")
        self.assertEqual(r.returncode, 1)
        self.assertIn("needs-triage", r.stderr)

    def test_unknown_ticket_is_refused(self):
        r = self.run_claim("claim", "42", "--by", "session-a")
        self.assertEqual(r.returncode, 1)

    def test_claim_reads_remote_not_stale_clone(self):
        # Another session claims from its own clone; ours is stale but must still refuse.
        other = self.tmp / "other"
        git(self.tmp, "clone", "-q", "-o", "forgejo", str(self.remote), str(other))
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-b", cwd=other).returncode, 0)
        r = self.run_claim("claim", "07", "--by", "session-a")
        self.assertEqual(r.returncode, 1)
        self.assertIn("session-b", r.stderr)

    def test_claim_does_not_touch_working_tree(self):
        (self.clone / "scratch.txt").write_text("uncommitted")
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        self.assertEqual((self.clone / "scratch.txt").read_text(), "uncommitted")
        self.assertIn("Status: ready-for-agent", (self.clone / ISSUES / "07-open.md").read_text())

    def test_claim_survives_unrelated_remote_change(self):
        other = self.tmp / "other"
        git(self.tmp, "clone", "-q", "-o", "forgejo", str(self.remote), str(other))
        (other / "x.txt").write_text("x")
        git(other, "add", "x.txt")
        git(other, "commit", "-q", "-m", "unrelated")
        git(other, "push", "-q", "forgejo", "main")
        r = self.run_claim("claim", "07", "--by", "session-a")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(git(self.remote, "show", "main:x.txt"), "x")

    def test_release_restores_previous_status(self):
        self.run_claim("claim", "07", "--by", "session-a")
        r = self.run_claim("release", "07", "--by", "session-a")
        self.assertEqual(r.returncode, 0, r.stderr)
        t = self.remote_file("07-open.md")
        self.assertIn("Status: ready-for-agent", t)
        self.assertNotIn("Claimed-by", t)

    def test_release_by_other_is_refused(self):
        self.run_claim("claim", "07", "--by", "session-a")
        r = self.run_claim("release", "07", "--by", "session-b")
        self.assertEqual(r.returncode, 1)

    def test_status_lists_claims(self):
        self.run_claim("claim", "07", "--by", "session-a")
        r = self.run_claim("status")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("07", r.stdout)
        self.assertIn("session-a", r.stdout)

    def add_readme(self, body):
        work = self.tmp / "work"
        git(self.tmp, "clone", "-q", str(self.remote), str(work))
        (work / "docs/tasks/feat/README.md").write_text(body)
        git(work, "add", "-A")
        git(work, "commit", "-q", "-m", "readme")
        git(work, "push", "-q", "origin", "main")

    def test_claim_and_release_refresh_ticket_table(self):
        # Ticket 44: the claim commit carries the refreshed table, so main
        # never holds a stale one.
        sys.path.insert(0, str(SCRIPT.parent))
        import ticket_table as tt
        self.add_readme(f"# Feat\n\n{tt.BEGIN}\n{tt.END}\n")
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        readme = git(self.remote, "show", "main:docs/tasks/feat/README.md")
        self.assertIn("| 07 | [Something](issues/07-open.md) | task | claimed | — |", readme)
        self.assertIn("| 08 | [Something](issues/08-done.md) | task | done | — |", readme)
        self.assertEqual(git(self.remote, "show", "--name-only", "--format=", "main").splitlines(),
                         ["docs/tasks/feat/README.md", f"{ISSUES}/07-open.md"])
        self.assertEqual(self.run_claim("release", "07", "--by", "session-a").returncode, 0)
        readme = git(self.remote, "show", "main:docs/tasks/feat/README.md")
        self.assertIn("| 07 | [Something](issues/07-open.md) | task | ready-for-agent | — |", readme)

    def test_readme_without_table_is_left_alone(self):
        self.add_readme("# Feat\n\nNo table.\n")
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        self.assertEqual(git(self.remote, "show", "--name-only", "--format=", "main"),
                         f"{ISSUES}/07-open.md")

    # Ticket 46: `new` reserves the next number on the remote.
    def test_new_reserves_next_number(self):
        r = self.run_claim("new", "add-thing", "--title", "Add the thing")
        self.assertEqual(r.returncode, 0, r.stderr)
        t = self.remote_file("10-add-thing.md")
        self.assertTrue(t.startswith("# 10 — Add the thing\n"))
        self.assertIn("Status: needs-triage", t)
        r = self.run_claim("new", "other-thing")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertTrue(self.remote_file("11-other-thing.md").startswith("# 11 — other-thing\n"))

    def test_new_reads_remote_not_stale_clone(self):
        # Another session filed 10 after this clone was made: we must get 11.
        self.assertEqual(self.run_claim("new", "first", cwd=self.tmp / "seed").returncode, 0)
        r = self.run_claim("new", "second")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.remote_file("11-second.md")

    def test_new_adds_row_to_ticket_table(self):
        sys.path.insert(0, str(SCRIPT.parent))
        import ticket_table as tt
        self.add_readme(f"# Feat\n\n{tt.BEGIN}\n{tt.END}\n")
        self.assertEqual(self.run_claim("new", "add-thing").returncode, 0)
        readme = git(self.remote, "show", "main:docs/tasks/feat/README.md")
        self.assertIn("| 10 | [add-thing](issues/10-add-thing.md) | task | needs-triage | — |", readme)

    def test_new_rejects_bad_slug(self):
        r = self.run_claim("new", "Bad Slug")
        self.assertEqual(r.returncode, 1)
        self.assertIn("slug", r.stderr)


if __name__ == "__main__":
    unittest.main()
