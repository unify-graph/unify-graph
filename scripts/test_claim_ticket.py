"""Tests for scripts/claim_ticket.py (tickets 38, 46, 53), on throwaway git repos.

Each test builds a bare "forgejo" remote holding one feature's tickets and a
working clone. Claims and number reservations are commits pushed to the
remote's `claims` branch (ticket 53), so the tests read that branch and check
that the remote's main never moves.
"""
import contextlib
import io
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

SCRIPT = pathlib.Path(__file__).resolve().parent / "claim_ticket.py"
ISSUES = "docs/tasks/feat/issues"
IDENTITY = dict(GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
                GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")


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
        self.main0 = git(self.remote, "rev-parse", "main")

    def run_claim(self, *args, cwd=None):
        # CI runners have no git identity; claim commits need one (commit-tree).
        env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
                   GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")
        return subprocess.run([sys.executable, "-I", str(SCRIPT), *args], cwd=cwd or self.clone,
                              capture_output=True, text=True, env=env)

    def remote_file(self, name):
        return git(self.remote, "show", f"main:{ISSUES}/{name}")

    def claim_record(self, num, check=True):
        return git(self.remote, "show", f"claims:feat/claims/{num}", check=check)

    def reserved(self, num):
        return git(self.remote, "show", f"claims:feat/reserved/{num}")

    def assertMainUnchanged(self):
        self.assertEqual(git(self.remote, "rev-parse", "main"), self.main0)

    def set_main(self, name, text):
        """Land a ticket edit on the remote's main (as a work branch would)."""
        work = self.tmp / "work"
        if not work.exists():
            git(self.tmp, "clone", "-q", str(self.remote), str(work))
        git(work, "pull", "-q", "origin", "main")
        (work / ISSUES / name).write_text(text)
        git(work, "add", "-A")
        git(work, "commit", "-q", "-m", f"edit {name}")
        git(work, "push", "-q", "origin", "main")
        self.main0 = git(self.remote, "rev-parse", "main")

    def in_process(self, fn):
        """Run fn() inside the clone with a git identity, as the script would run."""
        sys.path.insert(0, str(SCRIPT.parent))
        import claim_ticket as ct
        cwd = os.getcwd()
        try:
            os.chdir(self.clone)
            with mock.patch.dict(os.environ, IDENTITY):
                return fn(ct)
        finally:
            os.chdir(cwd)

    # Ticket 38 (storage moved to the claims branch by ticket 53).
    def test_claim_sets_status_and_claimant_on_remote(self):
        r = self.run_claim("claim", "07", "--by", "session-a")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("tasks: claim 07 (session-a) -> forgejo/claims ", r.stdout)
        t = self.claim_record("07")
        self.assertIn(f"Ticket: {ISSUES}/07-open.md", t)
        self.assertIn("Claimed-by: session-a", t)
        self.assertIn("ready-for-agent", t)  # status at claim time
        self.assertMainUnchanged()
        self.assertIn("Status: ready-for-agent", self.remote_file("07-open.md"))

    def test_second_claimant_is_refused(self):
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        r = self.run_claim("claim", "07", "--by", "session-b")
        self.assertEqual(r.returncode, 1)
        self.assertIn("session-a", r.stderr)

    def test_same_claimant_resume_is_idempotent(self):
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        before = git(self.remote, "rev-parse", "claims")
        r = self.run_claim("claim", "07", "--by", "session-a", "--resume")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(git(self.remote, "rev-parse", "claims"), before)
        self.assertMainUnchanged()

    def test_done_ticket_is_refused(self):
        r = self.run_claim("claim", "08", "--by", "session-a")
        self.assertEqual(r.returncode, 1)
        self.assertIn("done", r.stderr)

    def test_untriaged_ticket_is_refused(self):
        r = self.run_claim("claim", "09", "--by", "session-a")
        self.assertEqual(r.returncode, 1)
        self.assertIn("needs-triage", r.stderr)

    def test_same_name_reclaim_refused_unless_resume(self):
        # ticket 74: two sessions under one name must not both hold a ticket
        self.assertEqual(self.run_claim("claim", "07", "--by", "a").returncode, 0)
        r = self.run_claim("claim", "07", "--by", "a")
        self.assertEqual(r.returncode, 1)
        self.assertIn("already claimed under the name a", r.stderr)
        self.assertIn("--resume", r.stderr)
        r = self.run_claim("claim", "07", "--by", "a", "--resume")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("resuming", r.stdout)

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
        self.assertEqual(self.claim_record("07", check=False), "")
        self.assertMainUnchanged()
        # Released: another session can claim it now.
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-b").returncode, 0)

    def test_release_by_other_is_refused(self):
        self.run_claim("claim", "07", "--by", "session-a")
        r = self.run_claim("release", "07", "--by", "session-b")
        self.assertEqual(r.returncode, 1)
        self.assertIn("claimed by session-a, not session-b", r.stderr)
        self.assertIn("session-a", self.claim_record("07"))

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
        # Ticket 53: claims live off main, so main (and its generated table)
        # stays exactly as it was; the table is deterministic for a given main.
        sys.path.insert(0, str(SCRIPT.parent))
        import ticket_table as tt
        self.add_readme(f"# Feat\n\n{tt.BEGIN}\n{tt.END}\n")
        main = git(self.remote, "rev-parse", "main")
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        self.assertEqual(self.run_claim("release", "07", "--by", "session-a").returncode, 0)
        self.assertEqual(git(self.remote, "rev-parse", "main"), main)

    def test_readme_without_table_is_left_alone(self):
        self.add_readme("# Feat\n\nNo table.\n")
        main = git(self.remote, "rev-parse", "main")
        self.assertEqual(self.run_claim("claim", "07", "--by", "session-a").returncode, 0)
        self.assertEqual(git(self.remote, "rev-parse", "main"), main)

    # Ticket 46: `new` reserves the next number on the remote. Since ticket 53
    # the number is reserved on the claims branch and the stub is written into
    # the caller's working tree, to land with the ticket's first branch.
    def test_new_reserves_next_number(self):
        r = self.run_claim("new", "add-thing", "--title", "Add the thing")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("tasks: file 10 (add-thing) -> forgejo/claims ", r.stdout)
        self.assertIn(f"{ISSUES}/10-add-thing.md: stub written", r.stdout)
        self.assertIn("Slug: add-thing", self.reserved("10"))
        t = (self.clone / ISSUES / "10-add-thing.md").read_text()
        self.assertTrue(t.startswith("# 10 — Add the thing\n"))
        self.assertIn("Status: needs-triage", t)
        r = self.run_claim("new", "other-thing")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertTrue((self.clone / ISSUES / "11-other-thing.md").read_text()
                        .startswith("# 11 — other-thing\n"))
        self.assertMainUnchanged()

    def test_new_no_stub_reserves_only(self):
        r = self.run_claim("new", "add-thing", "--no-stub")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn(f"{ISSUES}/10-add-thing.md: reserved; no stub written", r.stdout)
        self.assertIn("Slug: add-thing", self.reserved("10"))
        self.assertFalse((self.clone / ISSUES / "10-add-thing.md").exists())

    def test_new_reads_remote_not_stale_clone(self):
        # Another session filed 10 after this clone was made: we must get 11.
        self.assertEqual(self.run_claim("new", "first", cwd=self.tmp / "seed").returncode, 0)
        r = self.run_claim("new", "second")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.reserved("11")
        self.assertTrue((self.clone / ISSUES / "11-second.md").is_file())
        self.assertFalse((self.clone / ISSUES / "10-first.md").exists())

    def test_new_adds_row_to_ticket_table(self):
        # The row goes into the working tree's table, next to the stub.
        sys.path.insert(0, str(SCRIPT.parent))
        import ticket_table as tt
        self.add_readme(f"# Feat\n\n{tt.BEGIN}\n{tt.END}\n")
        git(self.clone, "pull", "-q", "forgejo", "main")
        main = git(self.remote, "rev-parse", "main")
        self.assertEqual(self.run_claim("new", "add-thing").returncode, 0)
        readme = (self.clone / "docs/tasks/feat/README.md").read_text()
        self.assertIn("| 10 | [add-thing](issues/10-add-thing.md) | task | needs-triage | — |", readme)
        self.assertEqual(git(self.remote, "rev-parse", "main"), main)

    def test_new_rejects_bad_slug(self):
        r = self.run_claim("new", "Bad Slug")
        self.assertEqual(r.returncode, 1)
        self.assertIn("slug", r.stderr)

    # Ticket 53: the claims branch.
    def test_main_never_moves(self):
        for args in (("claim", "07", "--by", "a"), ("release", "07", "--by", "a"),
                     ("new", "thing"), ("status",), ("migrate", "--apply")):
            r = self.run_claim(*args)
            self.assertEqual(r.returncode, 0, (args, r.stderr))
        self.assertMainUnchanged()

    def test_claims_branch_is_created_as_orphan(self):
        self.assertEqual(git(self.remote, "branch", "--list", "claims"), "")
        self.assertEqual(self.run_claim("claim", "07", "--by", "a").returncode, 0)
        self.assertEqual(git(self.remote, "rev-list", "--count", "claims"), "1")
        self.assertEqual(git(self.remote, "ls-tree", "-r", "--name-only", "claims"), "feat/claims/07")

    def test_new_counts_reserved_and_landed_numbers(self):
        self.assertEqual(self.run_claim("new", "a").returncode, 0)  # reserves 10
        self.set_main("12-by-hand.md", ticket("12", "needs-triage"))  # landed past it
        r = self.run_claim("new", "b")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("file 13 (b)", r.stdout)

    def test_done_ticket_drops_out_of_status(self):
        # The work branch lands `Status: done`; the claim record is spent.
        self.run_claim("claim", "07", "--by", "session-a")
        self.set_main("07-open.md", ticket("07", "done"))
        r = self.run_claim("status")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertNotIn("07", r.stdout)
        r = self.run_claim("claim", "07", "--by", "session-b")
        self.assertEqual(r.returncode, 1)
        self.assertIn("done", r.stderr)

    # Races: session-b acts between session-a's fetch of the claims branch and
    # its push, so session-a's first push is rejected and it must retry.
    def race(self, a_args, b_args):
        fired = []

        def run(ct):
            real_fetch = ct.fetch

            def fetch(remote, branch, missing_ok=False):
                tip = real_fetch(remote, branch, missing_ok)
                if branch == "claims" and not fired:
                    fired.append(True)
                    rb = self.run_claim(*b_args, cwd=self.tmp / "seed")
                    self.assertEqual(rb.returncode, 0, rb.stderr)
                return tip

            out, err = io.StringIO(), io.StringIO()
            with mock.patch.object(ct, "fetch", fetch), \
                    contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                code = ct.main(list(a_args))
            return code, out.getvalue(), err.getvalue()

        result = self.in_process(run)
        self.assertTrue(fired)
        return result

    def test_race_for_one_ticket(self):
        # Neither session has created the claims branch yet: both build a root commit.
        code, _, err = self.race(("claim", "07", "--by", "session-a"),
                                 ("claim", "07", "--by", "session-b"))
        self.assertEqual(code, 1)
        self.assertIn("claimed by session-b", err)
        self.assertIn("session-b", self.claim_record("07"))
        self.assertMainUnchanged()

    def test_race_for_one_ticket_on_existing_branch(self):
        self.set_main("10-open.md", ticket("10", "ready-for-human"))
        self.assertEqual(self.run_claim("claim", "10", "--by", "x").returncode, 0)
        code, _, err = self.race(("claim", "07", "--by", "session-a"),
                                 ("claim", "07", "--by", "session-b"))
        self.assertEqual(code, 1)
        self.assertIn("claimed by session-b", err)
        self.assertIn("Claimed-by: x", self.claim_record("10"))

    def test_race_for_different_tickets_both_win(self):
        self.set_main("10-open.md", ticket("10", "ready-for-agent"))
        code, _, err = self.race(("claim", "07", "--by", "session-a"),
                                 ("claim", "10", "--by", "session-b"))
        self.assertEqual(code, 0, err)
        self.assertIn("session-a", self.claim_record("07"))
        self.assertIn("session-b", self.claim_record("10"))

    def test_race_for_next_number(self):
        code, _, err = self.race(("new", "mine"), ("new", "theirs"))
        self.assertEqual(code, 0, err)
        self.assertIn("Slug: theirs", self.reserved("10"))
        self.assertIn("Slug: mine", self.reserved("11"))
        self.assertTrue((self.clone / ISSUES / "11-mine.md").is_file())
        self.assertFalse((self.clone / ISSUES / "10-mine.md").exists())
        self.assertMainUnchanged()

    def test_concurrent_sessions(self):
        # Real processes, no hooks: exactly one claim wins and the numbers differ.
        clones = []
        for i in range(2):
            c = self.tmp / f"s{i}"
            git(self.tmp, "clone", "-q", "-o", "forgejo", str(self.remote), str(c))
            clones.append(c)
        env = dict(os.environ, **IDENTITY)

        def spawn(cwd, *args):
            return subprocess.Popen([sys.executable, "-I", str(SCRIPT), *args], cwd=cwd, env=env,
                                    stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        ps = [spawn(c, "claim", "07", "--by", f"s{i}") for i, c in enumerate(clones)]
        self.assertEqual(sorted(p.wait() for p in ps), [0, 1])
        ps = [spawn(c, "new", f"n{i}") for i, c in enumerate(clones)]
        self.assertEqual([p.wait() for p in ps], [0, 0])
        self.assertEqual(git(self.remote, "ls-tree", "-r", "--name-only", "claims", "feat/reserved/")
                         .splitlines(), ["feat/reserved/10", "feat/reserved/11"])
        self.assertMainUnchanged()

    # Legacy claims (`Status: claimed` + `Claimed-by:` on main) and migration.
    def add_legacy(self):
        self.set_main("07-open.md", ticket("07", "claimed",
                                           "Claimed-by: old-a (2026-12-01; was ready-for-agent)\n"))
        self.set_main("10-human.md", ticket("10", "claimed",
                                            "Claimed-by: old-b (2026-12-02; was ready-for-human)\n"))

    def test_legacy_claim_still_counts_before_migration(self):
        self.add_legacy()
        r = self.run_claim("claim", "07", "--by", "session-b")
        self.assertEqual(r.returncode, 1)
        self.assertIn("claimed by old-a since 2026-12-01", r.stderr)
        self.assertEqual(self.run_claim("claim", "07", "--by", "old-a").returncode, 1)  # ticket 74
        self.assertEqual(self.run_claim("claim", "07", "--by", "old-a", "--resume").returncode, 0)
        self.assertEqual(git(self.remote, "branch", "--list", "claims"), "")
        r = self.run_claim("status")
        self.assertIn(f"{ISSUES}/07-open.md: old-a since 2026-12-01", r.stdout)

    def test_migrate_dry_run_changes_nothing(self):
        self.add_legacy()
        r = self.run_claim("migrate")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn(f"{ISSUES}/07-open.md: would copy old-a since 2026-12-01", r.stdout)
        self.assertIn("2 claim(s) to copy; rerun with --apply", r.stdout)
        self.assertEqual(git(self.remote, "branch", "--list", "claims"), "")
        self.assertMainUnchanged()

    def test_migrate_keeps_every_claim(self):
        self.add_legacy()
        self.set_main("11-new.md", ticket("11", "ready-for-agent"))
        self.assertEqual(self.run_claim("claim", "11", "--by", "new-c").returncode, 0)
        before = self.run_claim("status").stdout
        self.assertEqual(len(before.splitlines()), 3)
        r = self.run_claim("migrate", "--apply")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("tasks: migrate 2 claim(s) from main -> forgejo/claims", r.stdout)
        self.assertEqual(self.run_claim("status").stdout, before)
        self.assertIn("Claimed-by: old-a (2026-12-01; was ready-for-agent)", self.claim_record("07"))
        self.assertIn("Claimed-by: old-b (2026-12-02; was ready-for-human)", self.claim_record("10"))
        self.assertMainUnchanged()
        tip = git(self.remote, "rev-parse", "claims")
        r = self.run_claim("migrate", "--apply")  # re-run: no-op
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("already on claims", r.stdout)
        self.assertEqual(git(self.remote, "rev-parse", "claims"), tip)

    def test_migrate_keeps_existing_record(self):
        self.add_legacy()

        def seed(ct):
            sha = ct.commit_ref(None, {"feat/claims/07": f"Ticket: {ISSUES}/07-open.md\n"
                                       "Claimed-by: other (2026-12-05; was ready-for-agent)\n"}, "seed")
            self.assertTrue(ct.push("forgejo", "claims", sha))
        self.in_process(seed)
        r = self.run_claim("migrate", "--apply")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("main says old-a, claims says other; kept claims", r.stdout)
        self.assertIn("Claimed-by: other", self.claim_record("07"))
        self.assertIn("Claimed-by: old-b", self.claim_record("10"))

    def test_legacy_release_then_reclaim(self):
        self.add_legacy()
        self.assertEqual(self.run_claim("migrate", "--apply").returncode, 0)
        r = self.run_claim("release", "07", "--by", "old-a")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("Released-by: old-a", self.claim_record("07"))
        self.assertNotIn("07-open", self.run_claim("status").stdout)
        r = self.run_claim("claim", "07", "--by", "session-b")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("Claimed-by: session-b", self.claim_record("07"))
        self.assertIn("was ready-for-agent", self.claim_record("07"))
        self.assertMainUnchanged()

    def test_legacy_release_before_migration(self):
        # Order-insensitive: a legacy claim released before migration stays released.
        self.add_legacy()
        self.assertEqual(self.run_claim("release", "10", "--by", "old-b").returncode, 0)
        r = self.run_claim("migrate", "--apply")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("10-human.md: released on claims; not copied", r.stdout)
        self.assertNotIn("10-human", self.run_claim("status").stdout)
        self.assertEqual(self.run_claim("claim", "10", "--by", "session-b").returncode, 0)

    def test_migrate_strip_local(self):
        self.add_legacy()
        git(self.clone, "pull", "-q", "forgejo", "main")
        r = self.run_claim("migrate", "--strip-local")  # dry run: nothing copied, nothing stripped
        self.assertNotIn("removed", r.stdout)
        self.assertIn("Claimed-by", (self.clone / ISSUES / "07-open.md").read_text())
        r = self.run_claim("migrate", "--apply", "--strip-local")
        self.assertEqual(r.returncode, 0, r.stderr)
        t = (self.clone / ISSUES / "07-open.md").read_text()
        self.assertIn("Status: ready-for-agent", t)
        self.assertNotIn("Claimed-by", t)
        self.assertIn("Status: ready-for-human", (self.clone / ISSUES / "10-human.md").read_text())


    def push_script(self, text):
        seed = self.tmp / "seed"
        (seed / "scripts").mkdir(exist_ok=True)
        (seed / "scripts/claim_ticket.py").write_text(text)
        git(seed, "add", "-A")
        git(seed, "commit", "-q", "-m", "script")
        git(seed, "push", "-q", "forgejo", "main")

    def test_stale_script_refused(self):
        # ticket 60: a copy that differs from the remote main's refuses every command
        self.push_script("# a newer claim_ticket.py\n")
        for args in (["claim", "07", "--by", "a"], ["status"]):
            r = self.run_claim(*args)
            self.assertEqual(r.returncode, 1, args)
            self.assertIn("differs from forgejo/main", r.stderr)
        self.assertEqual(self.claim_record("07", check=False), "")

    def test_current_script_runs(self):
        self.push_script(SCRIPT.read_text())
        self.assertEqual(self.run_claim("claim", "07", "--by", "a").returncode, 0)


if __name__ == "__main__":
    unittest.main()
