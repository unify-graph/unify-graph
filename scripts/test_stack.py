"""Tests for scripts/stack.py (ticket 41), on throwaway git repos.

Each test builds a bare "forgejo" remote, a bare "origin" remote (the GitHub
stand-in, which must never be pushed to) and a working clone. The fixer stands
in for check_counts.py --fix (README.md quotes the number of files in ents/)
and ticket_table.py --fix (docs/tasks/f/README.md lists each ticket's Status
between the table markers). The check command is injected (`true`, `false`,
...) so the tests stay fast.
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).resolve().parent / "stack.py"
IDENTITY = dict(GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
                GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")
BEGIN, END = "<!-- ticket-table:begin -->", "<!-- ticket-table:end -->"
FIXER = f"""\
import os, re
n = len(os.listdir("ents"))
t = open("README.md").read()
open("README.md", "w").write(re.sub(r"We have \\d+ entities", f"We have {{n}} entities", t))
issues = "docs/tasks/f/issues"
rows = "".join(f"{{name}}: {{re.search(r'^Status: (.*)$', open(os.path.join(issues, name)).read(), re.M)[1]}}\\n"
               for name in sorted(os.listdir(issues)))
t = open("docs/tasks/f/README.md").read()
open("docs/tasks/f/README.md", "w").write(
    re.sub(r"{BEGIN}.*?{END}", lambda m: "{BEGIN}\\n" + rows + "{END}", t, flags=re.S))
"""


def git(cwd, *args, check=True):
    r = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True,
                       env=dict(os.environ, **IDENTITY))
    if check and r.returncode:
        raise AssertionError(f"git {args} failed: {r.stderr}")
    return r.stdout.strip()


def readme(n, prose="Prose."):
    return f"# Graph\n\nWe have {n} entities.\n\n{prose}\n"


def table_readme(statuses, intro="Intro."):
    rows = "".join(f"{i:02d}-t.md: {s}\n" for i, s in enumerate(statuses, 1))
    return f"# Feature\n\n{intro}\n\n{BEGIN}\n{rows}{END}\n\nOutro.\n"


def issue(status):
    return f"# Ticket\n\nStatus: {status}\n"


class StackTest(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.forgejo = self.tmp / "forgejo.git"
        self.origin = self.tmp / "origin.git"
        for bare in (self.forgejo, self.origin):
            git(self.tmp, "init", "-q", "--bare", "--initial-branch=main", str(bare))
        self.clone = self.tmp / "clone"
        self.addCleanup(self.remove_worktrees)
        git(self.tmp, "init", "-q", "--initial-branch=main", str(self.clone))
        (self.clone / "ents").mkdir()
        (self.clone / "ents" / "base").write_text("x\n")
        (self.clone / "README.md").write_text(readme(1))
        (self.clone / "notes.txt").write_text("one\n")
        (self.clone / "docs/tasks/f/issues").mkdir(parents=True)
        for i in (1, 2):
            (self.clone / f"docs/tasks/f/issues/{i:02d}-t.md").write_text(issue("ready"))
        (self.clone / "docs/tasks/f/README.md").write_text(table_readme(["ready", "ready"]))
        self.commit("seed")
        self.fixer = self.tmp / "fixer.py"
        self.fixer.write_text(FIXER)
        git(self.clone, "remote", "add", "forgejo", str(self.forgejo))
        git(self.clone, "remote", "add", "origin", str(self.origin))
        git(self.clone, "push", "-q", "forgejo", "main")
        git(self.clone, "push", "-q", "origin", "main")

    def remove_worktrees(self):
        """Delete temp worktrees that refusals leave behind (outside self.tmp)."""
        for line in git(self.clone, "worktree", "list", "--porcelain", check=False).splitlines():
            path = pathlib.Path(line.removeprefix("worktree "))
            if line.startswith("worktree ") and path.parent.name.startswith("unify-stack-"):
                shutil.rmtree(path.parent, True)

    def commit(self, msg):
        git(self.clone, "add", "-A")
        git(self.clone, "commit", "-q", "-m", msg)

    def branch(self, name, files, base="main", push=True):
        """Create branch `name` from `base` with `files` written, push it to forgejo."""
        git(self.clone, "switch", "-q", "-c", name, base)
        for path, text in files.items():
            p = self.clone / path
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_text(text)
        self.commit(f"{name} work")
        if push:
            git(self.clone, "push", "-q", "forgejo", name)
        git(self.clone, "switch", "-q", "main")

    def stack(self, *args, check="true"):
        return subprocess.run(
            [sys.executable, "-I", str(SCRIPT), *args, "--check-cmd", check,
             "--fix-cmd", f"{sys.executable} {self.fixer}"],
            cwd=self.clone, capture_output=True, text=True, env=dict(os.environ, **IDENTITY))

    def remote(self, *args, bare=None):
        return git(bare or self.forgejo, *args, check=False)

    def remote_file(self, ref, path):
        return git(self.forgejo, "show", f"{ref}:{path}")

    def worktrees(self):
        return git(self.clone, "worktree", "list").count("\n") + 1

    # Done-when cases

    def test_clean_merge_pushes_integration_branch(self):
        self.branch("t/a", {"a.txt": "a\n"})
        r = self.stack("t/a", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.remote_file("integ", "a.txt"), "a")
        main = self.remote("rev-parse", "main")
        self.assertEqual(self.remote("merge-base", "--is-ancestor", main, "integ"), "")
        self.assertIn("git merge --ff-only forgejo/integ && git push forgejo main", r.stdout)
        self.assertEqual(self.worktrees(), 1)  # temp worktree removed
        self.assertEqual(git(self.clone, "status", "--porcelain"), "")  # checkout untouched

    def test_figure_refresh_is_committed(self):
        self.branch("t/ent", {"ents/new": "y\n"})
        r = self.stack("t/ent", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("We have 2 entities.", self.remote_file("integ", "README.md"))
        self.assertIn("generated: refresh after merging forgejo/t/ent",
                      self.remote("log", "-1", "--format=%s", "integ"))

    def test_conflict_is_refused(self):
        self.branch("integ", {"notes.txt": "integ side\n"})
        self.branch("t/c", {"notes.txt": "ticket side\n"})
        before = self.remote("rev-parse", "integ")
        r = self.stack("t/c", "integ")
        self.assertEqual(r.returncode, 1)
        self.assertIn("conflicts in: notes.txt", r.stderr)
        self.assertIn("worktree left for inspection", r.stderr)
        self.assertEqual(self.remote("rev-parse", "integ"), before)
        self.assertEqual(self.worktrees(), 2)  # left for inspection

    def test_failing_check_is_refused(self):
        self.branch("t/a", {"a.txt": "a\n"})
        r = self.stack("t/a", "integ", check="false")
        self.assertEqual(r.returncode, 1)
        self.assertIn("`false` failed", r.stderr)
        self.assertEqual(self.remote("rev-parse", "--verify", "-q", "refs/heads/integ"), "")
        self.assertEqual(self.worktrees(), 2)

    def test_never_pushes_origin(self):
        self.branch("t/a", {"a.txt": "a\n"})
        git(self.clone, "push", "-q", "origin", "t/a")
        before = self.remote("for-each-ref", bare=self.origin)
        r = self.stack("t/a", "integ", "--main")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.remote("for-each-ref", bare=self.origin), before)

    # Conflict resolution of figure files

    def test_figure_only_conflict_is_resolved_and_recomputed(self):
        self.branch("integ", {"ents/i": "i\n", "README.md": readme(2)})
        self.branch("t/d", {"ents/d1": "d\n", "ents/d2": "d\n", "README.md": readme(3)})
        r = self.stack("t/d", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        text = self.remote_file("integ", "README.md")
        self.assertIn("We have 4 entities.", text)
        self.assertNotIn("<<<<<<<", text)

    def test_prose_conflict_in_figure_file_is_refused(self):
        self.branch("integ", {"README.md": readme(1, "Integ prose.")})
        self.branch("t/p", {"README.md": readme(1, "Ticket prose.")})
        r = self.stack("t/p", "integ")
        self.assertEqual(r.returncode, 1)
        self.assertIn("prose differs", r.stderr)

    # Conflict resolution of ticket tables (docs/tasks/*/README.md)

    def test_ticket_table_conflict_is_resolved_and_regenerated(self):
        self.branch("integ", {"docs/tasks/f/issues/01-t.md": issue("done"),
                              "docs/tasks/f/README.md": table_readme(["done", "ready"])})
        self.branch("t/two", {"docs/tasks/f/issues/02-t.md": issue("done"),
                              "docs/tasks/f/README.md": table_readme(["ready", "done"])})
        r = self.stack("t/two", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("generated-only conflict", r.stdout)
        self.assertEqual(self.remote_file("integ", "docs/tasks/f/README.md") + "\n",
                         table_readme(["done", "done"]))

    def test_ticket_table_readme_prose_conflict_is_refused(self):
        self.branch("integ", {"docs/tasks/f/README.md": table_readme(["ready", "ready"], "A.")})
        self.branch("t/p", {"docs/tasks/f/README.md": table_readme(["ready", "ready"], "B.")})
        r = self.stack("t/p", "integ")
        self.assertEqual(r.returncode, 1)
        self.assertIn("prose differs", r.stderr)

    def test_stale_table_on_branch_is_regenerated(self):
        """A ticket branch that sets Status: done without touching the table."""
        self.branch("t/done", {"docs/tasks/f/issues/01-t.md": issue("done")})
        r = self.stack("t/done", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("01-t.md: done", self.remote_file("integ", "docs/tasks/f/README.md"))

    # Integration branch bookkeeping

    def test_already_merged_is_a_noop(self):
        self.branch("t/a", {"a.txt": "a\n"})
        self.assertEqual(self.stack("t/a", "integ").returncode, 0)
        tip = self.remote("rev-parse", "integ")
        r = self.stack("t/a", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("nothing to do", r.stdout)
        self.assertEqual(self.remote("rev-parse", "integ"), tip)

    def test_branch_already_in_main_creates_nothing(self):
        r = self.stack("t/none", "integ")
        self.assertEqual(r.returncode, 1)  # no such branch
        git(self.clone, "push", "-q", "forgejo", "main:refs/heads/t/old")
        r = self.stack("t/old", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("already in forgejo/main", r.stdout)
        self.assertEqual(self.remote("rev-parse", "--verify", "-q", "refs/heads/integ"), "")

    def test_lagging_integration_branch_gets_main_first(self):
        self.branch("integ", {"i.txt": "i\n"})
        self.branch("t/a", {"a.txt": "a\n"})
        (self.clone / "claim.txt").write_text("claimed\n")
        self.commit("tasks: claim")
        git(self.clone, "push", "-q", "forgejo", "main")
        r = self.stack("t/a", "integ")
        self.assertEqual(r.returncode, 0, r.stderr)
        main = self.remote("rev-parse", "main")
        self.assertEqual(
            subprocess.run(["git", "merge-base", "--is-ancestor", main, "integ"],
                           cwd=self.forgejo).returncode, 0)

    def test_main_flag_fast_forwards_main(self):
        self.branch("t/a", {"a.txt": "a\n"})
        r = self.stack("t/a", "integ", "--main")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(self.remote("rev-parse", "main"), self.remote("rev-parse", "integ"))

    def test_dry_run_pushes_nothing(self):
        self.branch("integ", {"notes.txt": "integ side\n"})
        self.branch("t/c", {"notes.txt": "ticket side\n"})
        refs = self.remote("for-each-ref")
        r = self.stack("t/c", "integ", "--dry-run")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn("would refuse, conflicts: notes.txt", r.stdout)
        self.assertEqual(self.remote("for-each-ref"), refs)
        self.assertEqual(self.worktrees(), 1)

    # Refusals

    def test_onto_main_is_refused(self):
        self.branch("t/a", {"a.txt": "a\n"})
        r = self.stack("t/a", "main")
        self.assertEqual(r.returncode, 1)
        self.assertIn("may not be main", r.stderr)

    def test_github_forgejo_url_is_refused(self):
        git(self.clone, "remote", "set-url", "forgejo", "git@github.com:x/y.git")
        r = self.stack("t/a", "integ")
        self.assertEqual(r.returncode, 1)
        self.assertIn("points at GitHub", r.stderr)

    def test_unpushed_local_commits_are_refused(self):
        self.branch("t/a", {"a.txt": "a\n"})
        git(self.clone, "switch", "-q", "t/a")
        (self.clone / "a.txt").write_text("more\n")
        self.commit("unpushed")
        git(self.clone, "switch", "-q", "main")
        r = self.stack("t/a", "integ")
        self.assertEqual(r.returncode, 1)
        self.assertIn("push it first", r.stderr)


if __name__ == "__main__":
    unittest.main()
