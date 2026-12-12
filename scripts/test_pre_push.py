"""Tests for the GitHub push guard (ticket 33): cd scripts && python3 -m unittest test_pre_push

Each test builds a throwaway repo in a temp dir with the tracked hooks
(scripts/hooks), a bare remote whose path contains "github", a fake
refs/remotes/forgejo/main, and a temp publish-rules dir with FAKE rules.
The real rules are never read: UNIFY_PUBLISH_RULES points at the temp dir.
"""
import json
import os
import shutil
import subprocess
import tempfile
import unittest

from pathlib import Path
NEVER = [ln for ln in (Path(__file__).resolve().parent / "never_published.txt").read_text().splitlines()
         if ln and not ln.startswith("#")]

HOOKS = Path(__file__).resolve().parent / "hooks"
UPSTREAMS = Path(__file__).resolve().parent / "check_upstreams.sh"
FF_CHECK = Path(__file__).resolve().parent / "publish_ff_check.sh"
CHECK_COPY = Path(__file__).resolve().parent / "publish_check_copy.sh"

PROJECT = "project@example.invalid"
PRIVATE = "private@example.invalid"
SECRET_TEXT = "fake-private-path-0xA1"
SECRET_MSG = "fake-session-4242"
SECRET_TOKEN = "fake-token-123"   # matched by a Python-only regex (\d)
STRANGER = "stranger@example.invalid"
WITHHELD = "Zebulon Quarkfeather"   # fake hashed candidate for the privacy scan (ticket 39)
WITHHELD_HASH = "sha256:" + "e" * 64
PRIVATE_TERM = "Fakeword-Qx7"   # synthetic entry in the fake private-terms.txt (ticket 73)
# Matches the hook's docs/*outreach* glob, but no publish replace-text rule, so the
# published copy of this test still builds a history the hook must refuse (ticket 93).
OUTREACH_FIXTURE = "docs/test-outreach-fixture.md"

FAKE_RULES = {
    # A comment naming an email must not make that email allowed.
    "mailmap": f"# old address: <{STRANGER}>\nProject <{PROJECT}> <{PRIVATE}>\n",
    "replace-text.txt": f"literal:{SECRET_TEXT}==>REDACTED\n" r"regex:fake-token-\d{3}==>X" "\n",
    # An anchored rule: ^ is a line start, as in the old line-based check.
    "replace-message.txt": "regex:fake-session-[0-9]+==>\nregex:^Ref: fake-[0-9]+==>\n",
    "private-terms.txt": f"# synthetic\n{PRIVATE_TERM.lower()}\n",
}


class Sandbox:
    """A source repo, a bare 'github' remote and a 'forgejo' remote, all local."""

    def __init__(self, root):
        self.root = Path(root)
        self.repo = self.root / "src"
        self.github = self.root / "github.git"
        self.forgejo = self.root / "forgejo.git"
        self.rules = self.root / "rules"
        self.rules.mkdir()
        for name, text in FAKE_RULES.items():
            (self.rules / name).write_text(text)
        self.env = {
            "PATH": os.environ["PATH"],
            "HOME": str(self.root),
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_CONFIG_GLOBAL": os.devnull,
            "UNIFY_PUBLISH_RULES": str(self.rules),
            # privacy_scan.py (run by publish_verify.sh) reads a fake .kb, never the real
            # names; HOME is the temp dir, so the secrets dir is absent and that class skipped.
            "UNIFY_PRIVACY_KB": str(self.root / "kb"),
        }
        kb = self.root / "kb"
        kb.mkdir()
        (kb / "candidates.cue").write_text(
            f'candidates: "{WITHHELD_HASH}": {{key_hash: "{WITHHELD_HASH}"}}\n')
        (kb / "candidates.local.cue").write_text("package kb\n\n_candidatesLocal: " + json.dumps(
            {"hashed": {WITHHELD_HASH: {"name": WITHHELD, "key": "zebulon_quarkfeather"}},
             "protected": {}, "salt": "0" * 64}) + "\n")
        self.identity(PROJECT)
        self.git("init", "-q", "--bare", str(self.github), cwd=self.root)
        self.git("init", "-q", "--bare", str(self.forgejo), cwd=self.root)
        self.git("init", "-q", "--initial-branch=main", str(self.repo), cwd=self.root)
        self.git("config", "core.hooksPath", str(HOOKS))
        self.git("remote", "add", "origin", str(self.github))
        self.git("remote", "add", "forgejo", str(self.forgejo))

    def identity(self, email):
        for who in ("AUTHOR", "COMMITTER"):
            self.env[f"GIT_{who}_NAME"] = "Project"
            self.env[f"GIT_{who}_EMAIL"] = email

    def git(self, *args, cwd=None, check=True):
        return subprocess.run(["git", *args], cwd=cwd or self.repo, env=self.env,
                              capture_output=True, text=True, check=check)

    def commit(self, path="README.md", text="hello\n", message="Add file"):
        f = self.repo / path
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text(text)
        self.git("add", path)
        self.git("commit", "-q", "--no-verify", "-m", message)  # skip the CUE pre-commit
        return self.git("rev-parse", "HEAD").stdout.strip()

    def mark_forgejo(self, ref="main"):
        """Pretend the current HEAD is on Forgejo (raw, unscrubbed history)."""
        self.git("update-ref", f"refs/remotes/forgejo/{ref}", "HEAD")

    def push(self, *refspecs, remote="origin"):
        return self.git("push", remote, *refspecs, check=False)


class PrePushGitHub(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="unify-pre-push-")
        self.sb = Sandbox(self.tmp)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def assertRefused(self, result, because):
        """Push refused, for the stated reason (so a test can't pass via another check)."""
        self.assertNotEqual(result.returncode, 0, result.stderr)
        self.assertIn("pre-push: refusing", result.stderr)
        self.assertIn(because, result.stderr)
        for s in (SECRET_TEXT, SECRET_MSG, SECRET_TOKEN, PRIVATE, STRANGER, WITHHELD, PRIVATE_TERM):   # counts only, never the private strings
            self.assertNotIn(s, result.stdout + result.stderr)

    def assertAllowed(self, result):
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_refuses_non_main_ref(self):
        self.sb.commit()
        self.sb.git("branch", "feature")
        self.assertRefused(self.sb.push("feature"), "only refs/heads/main")
        self.assertRefused(self.sb.push("main:refs/heads/other"), "only refs/heads/main")
        self.assertRefused(self.sb.push("main:refs/tags/v1"), "only refs/heads/main")

    def test_allows_clean_main(self):
        self.sb.commit()
        self.assertAllowed(self.sb.push("main"))

    def test_allows_branch_deletion(self):
        self.sb.commit()
        self.assertAllowed(self.sb.push("main"))
        # A stray branch already on GitHub (created behind the hook's back).
        self.sb.git("branch", "stray", "main", cwd=self.sb.github)
        self.assertAllowed(self.sb.push(":refs/heads/stray"))
        self.assertEqual(self.sb.git("branch", "--list", "stray", cwd=self.sb.github).stdout, "")

    def test_refuses_history_with_outreach_draft(self):
        self.sb.commit()
        self.sb.commit(path=OUTREACH_FIXTURE, text="dear x\n")
        self.sb.git("rm", "-q", OUTREACH_FIXTURE)
        self.sb.git("commit", "-q", "--no-verify", "-m", "Drop draft")
        self.assertRefused(self.sb.push("main"), "2 commits touch outreach drafts")

    def test_refuses_history_with_propublica_data(self):
        self.sb.commit()
        self.sb.commit(path="scripts/propublica_enriched.json", text="{}\n")
        self.sb.git("rm", "-q", "scripts/propublica_enriched.json")
        self.sb.git("commit", "-q", "--no-verify", "-m", "Drop it")
        self.assertRefused(self.sb.push("main"), "2 commits touch never-published paths")

    def test_refuses_draft_history_already_on_github(self):
        self.sb.commit(path="docs/outreach-notes.md", text="private\n")
        # Unscrubbed history reached GitHub once, behind the hook's back.
        self.sb.git("fetch", "-q", str(self.sb.repo), "main:main", cwd=self.sb.github)
        self.sb.git("fetch", "-q", "origin")
        self.sb.commit(path="b.txt")   # the new commit itself is clean
        self.assertRefused(self.sb.push("main"), "1 commits touch outreach drafts")

    def test_refuses_unmapped_identity(self):
        self.sb.commit()
        self.sb.identity(PRIVATE)
        self.sb.commit(path="b.txt")
        self.assertRefused(self.sb.push("main"), "1 identities not mapped")

    def test_refuses_unmapped_committer_only(self):
        self.sb.commit()
        self.sb.env["GIT_COMMITTER_EMAIL"] = STRANGER
        self.sb.commit(path="b.txt")
        self.assertRefused(self.sb.push("main"), "1 identities not mapped")

    def test_refuses_replace_text_match_in_old_content(self):
        self.sb.commit(path="notes.txt", text=f"see {SECRET_TEXT}\n")
        self.sb.commit(path="notes.txt", text="scrubbed later\n")
        self.assertRefused(self.sb.push("main"), "replace-text.txt rule 1 matches 2 times")

    def test_refuses_python_regex_rule_match(self):
        # filter-repo rules are Python regexes; \\d must not be read as a literal 'd'.
        self.sb.commit(path="notes.txt", text=f"token {SECRET_TOKEN}\n")
        self.assertRefused(self.sb.push("main"), "replace-text.txt rule 2 matches 1 times")

    def test_refuses_anchored_rule_match_in_older_message(self):
        self.sb.commit(message="Older\n\nRef: fake-77")
        self.sb.commit(path="b.txt")
        self.assertRefused(self.sb.push("main"), "replace-message.txt rule 2 matches 1 times")

    def test_refuses_invalid_regex_rule(self):
        self.sb.commit()
        with open(self.sb.rules / "replace-message.txt", "a") as f:
            f.write("regex:([unclosed==>\n")
        self.assertRefused(self.sb.push("main"), "replace-message.txt rule 3 is not a valid pattern")

    def test_refuses_withheld_name_in_old_content(self):
        self.sb.commit(path="notes.txt", text=f"met {WITHHELD}\n")
        self.sb.commit(path="notes.txt", text="withheld later\n")
        self.assertRefused(self.sb.push("main"), "privacy-scan: rev")

    def test_refuses_private_term_in_tip_tree(self):
        self.sb.commit(path="docs/notes.md", text=f"intro\nsee {PRIVATE_TERM} here\n")
        r = self.sb.push("main")
        self.assertRefused(r, "private-terms: docs/notes.md:2")
        self.assertIn("1 hits", r.stderr)

    def test_private_term_removed_before_tip_is_allowed(self):
        # Tip tree only (ticket 73); history is left to the replace rules.
        self.sb.commit(path="docs/notes.md", text=f"{PRIVATE_TERM}\n")
        self.sb.commit(path="docs/notes.md", text="reworded\n")
        self.assertAllowed(self.sb.push("main"))

    def test_allows_without_private_terms_file(self):
        (self.sb.rules / "private-terms.txt").unlink()
        self.sb.commit(path="docs/notes.md", text=f"{PRIVATE_TERM}\n")
        r = self.sb.push("main")
        self.assertAllowed(r)
        self.assertIn("private wording check skipped", r.stderr)

    def test_refuses_replace_message_match(self):
        self.sb.commit(message=f"Fix it\n\nSession: {SECRET_MSG}")
        self.assertRefused(self.sb.push("main"), "replace-message.txt rule 1 matches 1 times")

    def test_refuses_when_rules_dir_missing(self):
        self.sb.commit()
        self.sb.env["UNIFY_PUBLISH_RULES"] = str(self.sb.root / "no-such-rules")
        self.assertRefused(self.sb.push("main"), "missing rules file")

    def test_refuses_when_a_rules_file_missing(self):
        self.sb.commit()
        (self.sb.rules / "replace-message.txt").unlink()
        self.assertRefused(self.sb.push("main"), "missing rules file")

    def test_refuses_commit_reachable_from_forgejo(self):
        self.sb.commit()
        self.sb.mark_forgejo("main")
        self.assertRefused(self.sb.push("main"), "refs/remotes/forgejo/*")

    def test_refuses_history_built_on_forgejo(self):
        self.sb.commit()
        self.sb.mark_forgejo("some/branch")
        self.sb.commit(path="b.txt")   # main builds on raw Forgejo history
        self.assertRefused(self.sb.push("main"), "refs/remotes/forgejo/*")

    # Rewrite guard (ticket 86): a non-fast-forward push to main needs UNIFY_ALLOW_REWRITE=1.
    def published_then_rewritten(self):
        self.sb.commit()
        self.sb.commit(path="b.txt")
        self.assertAllowed(self.sb.push("main"))
        self.sb.git("reset", "-q", "--hard", "HEAD~1")
        self.sb.commit(path="c.txt", message="Rewritten")

    def test_allows_fast_forward_push(self):
        self.sb.commit()
        self.assertAllowed(self.sb.push("main"))
        self.sb.commit(path="b.txt")
        published = self.sb.git("rev-parse", "origin/main").stdout.strip()
        self.assertAllowed(self.sb.push(f"--force-with-lease=main:{published}", "main"))

    def test_refuses_non_fast_forward_without_approval(self):
        self.published_then_rewritten()
        r = self.sb.push("--force", "main")
        self.assertRefused(r, "would rewrite published history")
        self.assertIn("UNIFY_ALLOW_REWRITE=1", r.stderr)
        self.assertIn("explicit approval", r.stderr)
        self.assertNotEqual(self.sb.git("rev-parse", "main").stdout,
                            self.sb.git("rev-parse", "main", cwd=self.sb.github).stdout)

    def test_refuses_non_fast_forward_when_published_commit_is_unknown_here(self):
        self.sb.commit()
        self.assertAllowed(self.sb.push("main"))
        # A history built elsewhere that never held the published commit.
        self.sb.git("checkout", "-q", "--orphan", "other")
        self.sb.commit(path="x.txt")
        self.sb.git("branch", "-D", "main")
        self.sb.git("branch", "-m", "main")
        self.sb.git("update-ref", "-d", "refs/remotes/origin/main")
        self.sb.git("reflog", "expire", "--expire=now", "--all")
        self.sb.git("gc", "-q", "--prune=now")
        self.assertRefused(self.sb.push("--force", "main"), "would rewrite published history")

    def test_allows_non_fast_forward_with_approval(self):
        self.published_then_rewritten()
        self.sb.env["UNIFY_ALLOW_REWRITE"] = "1"
        self.assertAllowed(self.sb.push("--force", "main"))
        self.assertEqual(self.sb.git("rev-parse", "main").stdout,
                         self.sb.git("rev-parse", "main", cwd=self.sb.github).stdout)

    def test_approval_does_not_skip_publish_checks(self):
        self.published_then_rewritten()
        self.sb.commit(path="notes.txt", text=f"see {SECRET_TEXT}\n")
        self.sb.env["UNIFY_ALLOW_REWRITE"] = "1"
        self.assertRefused(self.sb.push("--force", "main"), "replace-text.txt rule 1 matches")

    def test_non_github_remote_unchanged(self):
        self.sb.identity(PRIVATE)
        self.sb.commit(path=OUTREACH_FIXTURE, text=f"{SECRET_TEXT}\n")
        self.sb.mark_forgejo("main")
        self.sb.git("branch", "feature")
        self.assertAllowed(self.sb.push("main", "feature", remote="forgejo"))

    # CI installs git-filter-repo, so there a missing one fails instead of skipping.
    @unittest.skipUnless(shutil.which("git-filter-repo") or os.environ.get("CI"),
                         "git-filter-repo not installed")
    def test_allows_publish_github_rewrite(self):
        # Dirty Forgejo history, every kind of private content.
        self.sb.identity(PRIVATE)
        self.sb.commit(message=f"Start\n\nSession: {SECRET_MSG}")
        self.sb.commit(path=OUTREACH_FIXTURE, text="dear x\n")
        self.sb.commit(path="notes.txt", text=f"see {SECRET_TEXT}\n")
        self.sb.commit(path="scripts/propublica_enriched.json", text="{}\n")
        self.sb.mark_forgejo("main")
        self.assertRefused(self.sb.push("main"), "refs/remotes/forgejo/*")
        # The rewrite `just publish-github` makes (same filter-repo flags), in a fresh clone.
        out = self.sb.root / "publish"
        self.sb.git("init", "-q", "--initial-branch=unborn", str(out), cwd=self.sb.root)
        self.sb.git("fetch", "-q", str(self.sb.repo), "+refs/remotes/forgejo/main:refs/heads/main", cwd=out)
        self.sb.git("checkout", "-q", "main", cwd=out)
        r = self.sb.rules
        self.sb.git("filter-repo", "--force", "--quiet", "--invert-paths", "--path-glob", "docs/*outreach*",
                    *[a for p in NEVER for a in ("--path", p)],
                    "--mailmap", str(r / "mailmap"), "--replace-text", str(r / "replace-text.txt"),
                    "--replace-message", str(r / "replace-message.txt"), cwd=out)
        self.sb.git("config", "core.hooksPath", str(HOOKS), cwd=out)
        self.sb.git("remote", "add", "origin", str(self.sb.github), cwd=out)
        self.assertAllowed(self.sb.git("push", "origin", "main", cwd=out, check=False))


class PublishFastForwardCheck(unittest.TestCase):
    """scripts/publish_ff_check.sh, the last step of `just publish-github` (ticket 86).

    The sandbox repo stands in for the publish copy; its origin is the local bare
    'github' remote, so nothing touches the network.
    """

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="unify-ff-check-")
        self.sb = Sandbox(self.tmp)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_check(self):
        return subprocess.run(["bash", str(FF_CHECK)], cwd=self.sb.repo, env=self.sb.env,
                              capture_output=True, text=True)

    def publish(self):
        self.sb.git("push", "-q", "--no-verify", "origin", "main")
        return self.sb.git("rev-parse", "main").stdout.strip()

    def test_first_publish_prints_lease_for_absent_main(self):
        self.sb.commit()
        r = self.run_check()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn(f"git -C {self.sb.repo} push --force-with-lease=main: origin main", r.stdout)

    def test_fast_forward_prints_lease_line(self):
        self.sb.commit()
        published = self.publish()
        self.sb.commit(path="b.txt")
        r = self.run_check()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertIn(f"git -C {self.sb.repo} push --force-with-lease=main:{published} origin main", r.stdout)
        self.assertNotIn("REWRITES", r.stdout + r.stderr)
        self.assertNotIn("--force ", r.stdout)

    def test_non_fast_forward_exits_non_zero_with_warning(self):
        self.sb.commit()
        self.sb.commit(path="b.txt")
        self.sb.commit(path="c.txt")
        self.publish()
        self.sb.git("reset", "-q", "--hard", "HEAD~2")
        self.sb.commit(path="d.txt", message="Rewritten")
        r = self.run_check()
        self.assertEqual(r.returncode, 1, r.stderr)
        self.assertIn("REWRITES PUBLISHED HISTORY: needs maintainer OK", r.stderr)
        self.assertIn("2 currently published commits would become unreachable", r.stderr)
        self.assertNotIn("push", r.stdout)

    def test_unreadable_origin_fails(self):
        self.sb.commit()
        self.sb.git("remote", "set-url", "origin", str(self.sb.root / "missing.git"))
        r = self.run_check()
        self.assertEqual(r.returncode, 2, r.stderr)
        self.assertEqual(r.stdout, "")


def _just_binary():
    """The real just binary: a mise shim does not work with the sandbox's HOME."""
    if shutil.which("mise"):
        r = subprocess.run(["mise", "which", "just"], capture_output=True, text=True)
        if r.returncode == 0 and r.stdout.strip():
            return r.stdout.strip()
    return shutil.which("just")


# A test in the published tree whose fixture a replace-text rule rewrites (ticket 94,
# the ticket 93 failure in small): after the rewrite the fixture no longer matches its glob.
FIXTURE_TEST = f"""import fnmatch, unittest
FIXTURE = "docs/{SECRET_TEXT}.md"
class Fixture(unittest.TestCase):
    def test_fixture_matches_glob(self):
        self.assertTrue(fnmatch.fnmatch(FIXTURE, "docs/*0xA1*"))
"""
COPY_JUSTFILE = """fixture-test:
    python3 -m unittest -q test_fixture

check-published:
    #!/usr/bin/env bash
    "{{just_executable()}}" fixture-test || { echo "check-published: failed: fixture-test" >&2; exit 1; }
"""


@unittest.skipUnless((shutil.which("git-filter-repo") and _just_binary()) or os.environ.get("CI"),
                     "git-filter-repo or just not installed")
class PublishCheckCopy(unittest.TestCase):
    """scripts/publish_check_copy.sh between publish_verify.sh and publish_ff_check.sh in
    `just publish-github` (ticket 94): a rewrite that breaks a test fixture stops the
    publish, names the failing check and prints no push line."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="unify-check-copy-")
        self.sb = Sandbox(self.tmp)
        self.sb.env["PATH"] = f"{Path(_just_binary()).parent}{os.pathsep}{self.sb.env['PATH']}"
        self.sb.commit(path="justfile", text=COPY_JUSTFILE)
        self.sb.commit(path="test_fixture.py", text=FIXTURE_TEST)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def publish(self, rules):
        """The publish-github steps after the rewrite: check the copy, then the push line."""
        out = self.sb.root / "publish"
        self.sb.git("init", "-q", "--initial-branch=unborn", str(out), cwd=self.sb.root)
        self.sb.git("fetch", "-q", str(self.sb.repo), "+refs/heads/main:refs/heads/main", cwd=out)
        self.sb.git("checkout", "-q", "main", cwd=out)
        self.sb.git("filter-repo", "--force", "--quiet", *rules, cwd=out)
        self.sb.git("remote", "add", "origin", str(self.sb.github), cwd=out)
        return subprocess.run(["bash", "-c", 'bash "$1" || exit 1; bash "$2"', "_",
                               str(CHECK_COPY), str(FF_CHECK)],
                              cwd=out, env=self.sb.env, capture_output=True, text=True)

    def test_rule_that_rewrites_a_fixture_fails_the_publish(self):
        r = self.publish(["--replace-text", str(self.sb.rules / "replace-text.txt")])
        self.assertNotEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("publish-check-copy: the cleaned copy fails: fixture-test", r.stderr)
        self.assertNotIn("Publish with:", r.stdout + r.stderr)
        self.assertNotIn("push", r.stdout)

    def test_copy_that_passes_prints_the_push_line(self):
        r = self.publish(["--mailmap", str(self.sb.rules / "mailmap")])
        self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
        self.assertIn("Publish with:", r.stdout)
        self.assertNotIn("fails", r.stderr)


class UpstreamWarning(unittest.TestCase):
    """scripts/check_upstreams.sh warns (never fails) when a branch tracks origin."""

    def setUp(self):
        self.tmp = tempfile.mkdtemp(prefix="unify-upstreams-")
        self.sb = Sandbox(self.tmp)
        self.sb.commit()
        self.sb.git("push", "-q", "--no-verify", "forgejo", "main")
        self.sb.git("fetch", "-q", "forgejo")
        self.sb.git("branch", "-u", "forgejo/main", "main")

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_check(self):
        return subprocess.run(["bash", str(UPSTREAMS)], cwd=self.sb.repo, env=self.sb.env,
                              capture_output=True, text=True)

    def test_quiet_when_nothing_tracks_origin(self):
        r = self.run_check()
        self.assertEqual((r.returncode, r.stdout, r.stderr), (0, "", ""))

    def test_warns_when_a_branch_tracks_origin(self):
        self.sb.git("push", "-q", "--no-verify", "origin", "main:refs/heads/old")
        self.sb.git("fetch", "-q", "origin")
        self.sb.git("branch", "--track", "leaky", "origin/old")
        r = self.run_check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("leaky", r.stderr)
        self.assertNotIn("main", r.stderr)


if __name__ == "__main__":
    unittest.main()
