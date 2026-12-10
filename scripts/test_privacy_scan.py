"""Tests for the privacy and secrets scan (ticket 39): cd scripts && python3 -m unittest test_privacy_scan

Every test builds a throwaway git repo, a fake .kb dir (candidates.cue with
hashed records, a fake candidates.local.cue naming them, an allowlist) and a
fake secrets dir, and runs scripts/privacy_scan.py as the hooks do. The real
.kb and ~/.config/unify-graph are never read: UNIFY_PRIVACY_KB and
UNIFY_SECRETS_DIR point at the temp dirs. All names and secrets are invented.
Secret-shaped strings are assembled at run time so this file does not trip
the tree scan itself.
"""
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SCAN = Path(__file__).resolve().parent / "privacy_scan.py"
SALT = "0" * 64

WITHHELD = "Zebulon Quarkfeather"        # hashed candidate
PROTECTED = "Ottoline Brindlewick"      # protected exclusion (hashed)
APPROVED = "Cassius Fernhollow"         # hashed, but allowlisted
PLAIN = "Mirabel Hostetler"             # plain record: public, never flagged
MONONYM = "Quillon"                     # one token: ignored
DUCK = "fake.person" + "@" + "duck.com"
ENV_SECRET = "fakeSecretValue0xC0FFEE"
SHORT_SECRET = "abc1234"                # under 8 chars: ignored


def key(name):
    return "_".join(name.lower().replace(".", "").split())


def kh(name):
    return "sha256:" + hashlib.sha256(f"{SALT}:{key(name)}".encode()).hexdigest()


def git(cwd, *args, check=True):
    return subprocess.run(["git", *args], cwd=cwd, check=check, capture_output=True, text=True,
                          env={**os.environ, "GIT_AUTHOR_NAME": "t", "GIT_AUTHOR_EMAIL": "t@example.invalid",
                               "GIT_COMMITTER_NAME": "t", "GIT_COMMITTER_EMAIL": "t@example.invalid"})


class Sandbox:
    def __init__(self, root, local=True, secrets=True, allow=True):
        self.root = Path(root)
        self.repo = self.root / "repo"
        self.kb = self.root / "kb"
        self.secrets = self.root / "secrets"
        self.repo.mkdir()
        self.kb.mkdir()
        git(self.repo, "init", "-q", "--initial-branch=main")
        git(self.repo, "config", "commit.gpgsign", "false")
        hashed = [WITHHELD, APPROVED, MONONYM]
        lines = ["package kb", "", "candidates: {"]
        for n in hashed:
            lines.append(f'\t"{kh(n)}": {{key: "{kh(n)}", status: "pending", nominated_by: "sweep", '
                         f'extractions: {{}}, key_hash: "{kh(n)}", last_seen: "2026-12-09"}}')
        lines.append(f'\t"{kh(PROTECTED)}": {{key: "{kh(PROTECTED)}", status: "excluded", reason: "minor", '
                     f'excluded_class: "minor", nominated_by: "sweep", extractions: {{}}, '
                     f'key_hash: "{kh(PROTECTED)}", last_seen: "2026-12-09"}}')
        lines.append(f'\t{key(PLAIN)}: {{name: "{PLAIN}", status: "pending", nominated_by: "human", '
                     f'extractions: {{}}, last_seen: "2026-12-09"}}')
        lines.append("}")
        (self.kb / "candidates.cue").write_text("\n".join(lines) + "\n")
        if local:
            data = {"hashed": {kh(n): {"name": n, "key": key(n), "extractions": {}} for n in hashed},
                    "protected": {kh(PROTECTED): {"name": PROTECTED, "key": key(PROTECTED)}},
                    "salt": SALT}
            (self.kb / "candidates.local.cue").write_text(
                "// fake\npackage kb\n\n_candidatesLocal: " + json.dumps(data, indent="\t") + "\n")
        allowed = {kh(APPROVED): "fake approval"} if allow else {}
        body = "".join(f'\t"{h}": {{reason: "{r}"}}\n' for h, r in allowed.items())
        (self.kb / "privacy-allowlist.cue").write_text(
            "package kb\n\nprivacyAllowlist: {\n" + body + "}\n")
        if secrets:
            self.secrets.mkdir()
            (self.secrets / "fake.env").write_text(
                f"# comment\nFAKE_A=\"{ENV_SECRET}\"\nFAKE_B={SHORT_SECRET}\n")
        self.write("README.md", f"Clean text that names {PLAIN} and {APPROVED}.\n")
        self.commit("init")

    def write(self, path, text):
        p = self.repo / path
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text)

    def commit(self, msg):
        git(self.repo, "add", "-A")
        git(self.repo, "commit", "-q", "-m", msg)

    def scan(self, *args, ci=False):
        env = {k: v for k, v in os.environ.items()
               if k not in ("CI", "GITHUB_ACTIONS", "FORGEJO_ACTIONS", "GITEA_ACTIONS")}
        env.update({"UNIFY_PRIVACY_KB": str(self.kb), "UNIFY_SECRETS_DIR": str(self.secrets)})
        if ci:
            env["CI"] = "true"
        return subprocess.run(["python3", "-I", str(SCAN), *args], cwd=self.repo, env=env,
                              capture_output=True, text=True)


class PrivacyScan(unittest.TestCase):
    def sandbox(self, **kw):
        d = tempfile.mkdtemp(prefix="test_privacy-")
        self.addCleanup(shutil.rmtree, d)
        return Sandbox(d, **kw)

    def assert_fails(self, out, *where):
        self.assertEqual(out.returncode, 1, out.stdout + out.stderr)
        for w in where:
            self.assertIn(w, out.stderr)
        self.assert_no_leak(out)

    def assert_no_leak(self, out):
        for s in (WITHHELD, PROTECTED, APPROVED, DUCK, ENV_SECRET, key(WITHHELD)):
            self.assertNotIn(s, out.stdout + out.stderr)

    # ── names ──
    def test_clean_tree_passes(self):
        out = self.sandbox().scan("tree")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_withheld_name_fails_with_file_line_only(self):
        s = self.sandbox()
        s.write("notes/a.md", f"line one\nmet {WITHHELD} today\n")
        self.assert_fails(s.scan("tree"), "notes/a.md:2", "withheld name")

    def test_protected_name_fails(self):
        s = self.sandbox()
        s.write("b.txt", f"{PROTECTED}\n")
        self.assert_fails(s.scan("tree"), "b.txt:1")

    def test_normalised_key_form_fails(self):
        s = self.sandbox()
        s.write("c.json", f'{{"id": "{key(WITHHELD)}"}}\n')
        self.assert_fails(s.scan("tree"), "c.json:1: withheld name (key form)")

    def test_show_hashes_prints_key_hash_not_name(self):
        s = self.sandbox()
        s.write("c2.md", f"{WITHHELD}\n")
        self.assert_fails(s.scan("tree", "--show-hashes"), f"c2.md:1: withheld name [{kh(WITHHELD)}]")

    def test_name_split_by_other_whitespace_fails(self):
        s = self.sandbox()
        first, last = WITHHELD.split()
        s.write("q.md", f"one\n{first}  {last}\nand {first}\n{last}\n")
        self.assert_fails(s.scan("tree"), "q.md:2", "q.md:3")

    def test_same_blob_under_two_paths_reports_both(self):
        s = self.sandbox()
        s.write("r1.md", f"{WITHHELD}\n")
        s.write("r2.md", f"{WITHHELD}\n")
        s.commit("two copies")
        self.assert_fails(s.scan("rev", "HEAD"), "r1.md", "r2.md")

    def test_partial_word_and_other_case_pass(self):
        s = self.sandbox()
        s.write("d.md", f"{WITHHELD}son and {WITHHELD.upper()}\n")
        self.assertEqual(s.scan("tree").returncode, 0)

    def test_allowlisted_plain_and_single_token_names_pass(self):
        s = self.sandbox()
        s.write("e.md", f"{APPROVED}, {PLAIN} and {MONONYM}\n")
        out = s.scan("tree")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_without_allowlist_entry_the_approved_name_fails(self):
        s = self.sandbox(allow=False)
        self.assert_fails(s.scan("tree"), "README.md:1")

    def test_missing_local_names_file_skips_names_with_note_in_ci(self):
        s = self.sandbox(local=False)
        s.write("f.md", f"{WITHHELD}\n")
        out = s.scan("tree", ci=True)
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("names file absent", out.stderr)

    def test_missing_local_names_file_fails_outside_ci(self):
        # ticket 59: an unlinked worktree must not pass the withheld-name scan silently
        s = self.sandbox(local=False)
        s.write("f.md", "nothing here\n")
        out = s.scan("tree")
        self.assertEqual(out.returncode, 1, out.stderr)
        self.assertIn("just setup", out.stderr)

    # ── secrets ──
    def test_duck_address_fails(self):
        s = self.sandbox()
        s.write("g.md", f"mail {DUCK}\n")
        self.assert_fails(s.scan("tree"), "g.md:1", "duck.com")

    def test_token_assignment_with_value_fails(self):
        s = self.sandbox()
        s.write("h.sh", "export FAKE_" + "TOKEN=" + "abc123def456\n")
        self.assert_fails(s.scan("tree"), "h.sh:1")

    def test_key_and_secret_assignments_fail(self):
        s = self.sandbox()
        s.write("i.env", "X_API_" + "KEY=zz9\nY_" + "SECRET='qq8'\nZ_" + "TOKEN=abc...def\n")
        out = s.scan("tree")
        self.assert_fails(out, "i.env:1", "i.env:2", "i.env:3")

    def test_assignment_placeholders_pass(self):
        s = self.sandbox()
        s.write("j.md", "FAKE_" + "TOKEN=<token>\nA_" + "KEY=${A_KEY}\nB_" + "KEY=dugusa_...\n"
                "C_" + "TOKEN=\nD_" + "KEY=$(cat f)\n")
        out = s.scan("tree")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_value_from_env_file_fails(self):
        s = self.sandbox()
        s.write("k.py", f"x = 'pre{ENV_SECRET}post'\n")
        self.assert_fails(s.scan("tree"), "k.py:1", "env value")

    def test_short_env_value_ignored(self):
        s = self.sandbox()
        s.write("l.txt", f"{SHORT_SECRET}\n")
        self.assertEqual(s.scan("tree").returncode, 0)

    def test_missing_secrets_dir_skips_with_note(self):
        s = self.sandbox(secrets=False)
        s.write("m.txt", f"{ENV_SECRET}\n")
        out = s.scan("tree")
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("secrets dir absent", out.stderr)

    # ── staged (pre-commit) ──
    def test_staged_scans_index_not_worktree(self):
        s = self.sandbox()
        s.write("n.md", f"{WITHHELD}\n")
        self.assertEqual(s.scan("staged").returncode, 0)        # not staged yet
        git(s.repo, "add", "n.md")
        self.assert_fails(s.scan("staged"), "n.md:1")
        s.write("n.md", "clean now\n")                            # index still has it
        self.assert_fails(s.scan("staged"), "n.md:1")

    def test_staged_local_names_file_fails(self):
        s = self.sandbox()
        s.write(".kb/candidates.local.cue", "package kb\n")
        git(s.repo, "add", "-f", ".kb/candidates.local.cue")
        self.assert_fails(s.scan("staged"), "candidates.local.cue")

    def test_staged_deletion_passes(self):
        s = self.sandbox()
        git(s.repo, "rm", "-q", "README.md")
        self.assertEqual(s.scan("staged").returncode, 0)

    # ── history (publish verifier) ──
    def test_rev_finds_name_removed_later(self):
        s = self.sandbox()
        s.write("o.md", f"{WITHHELD}\n")
        s.commit("add")
        s.write("o.md", "gone\n")
        s.commit("remove")
        self.assertEqual(s.scan("tree").returncode, 0)
        self.assert_fails(s.scan("rev", "HEAD"), "o.md")

    def test_rev_finds_name_in_commit_message(self):
        s = self.sandbox()
        s.write("p.md", "x\n")
        s.commit(f"talked to {WITHHELD}")
        self.assert_fails(s.scan("rev", "HEAD"), "commit message")

    def test_rev_clean_history_passes(self):
        s = self.sandbox()
        out = s.scan("rev", "HEAD")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_rev_flags_committed_local_names_file(self):
        s = self.sandbox()
        s.write(".kb/candidates.local.cue", "package kb\n")
        git(s.repo, "add", "-f", ".kb/candidates.local.cue")
        git(s.repo, "commit", "-q", "-m", "oops")
        self.assert_fails(s.scan("rev", "HEAD"), "candidates.local.cue")

    # ── dir (built site data, ticket 69) ──
    def built(self, s, files):
        """Synthetic build output outside the repo's tracked files: a gitignored site/data."""
        s.write(".gitignore", "site/data/\n")
        s.commit("ignore build output")
        for rel, text in files.items():
            s.write(f"site/data/{rel}", text)
        return "site/data"

    def test_dir_withheld_name_in_built_file_fails(self):
        s = self.sandbox()
        d = self.built(s, {"entities.json": f'[\n  {{"name": "{WITHHELD}"}}\n]\n'})
        self.assertEqual(s.scan("tree").returncode, 0)            # gitignored: tree mode can't see it
        self.assert_fails(s.scan("dir", d), "site/data/entities.json:2", "withheld name")

    def test_dir_allowlisted_name_passes(self):
        s = self.sandbox()
        d = self.built(s, {"entities.json": f'{{"name": "{APPROVED}", "id": "{key(APPROVED)}"}}\n',
                           "sub/graph.toon": f"{PLAIN} {MONONYM}\n"})
        out = s.scan("dir", d)
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("dir site/data (2 files): 0 findings", out.stderr)

    def test_dir_secret_in_built_file_fails(self):
        s = self.sandbox()
        d = self.built(s, {"a/meta.json": f'{{"x": "{ENV_SECRET}"}}\n', "b.txt": f"mail {DUCK}\n"})
        self.assert_fails(s.scan("dir", d), "site/data/a/meta.json:1: env value",
                          "site/data/b.txt:1: duck.com")

    def test_dir_flags_local_names_file_in_build_output(self):
        s = self.sandbox()
        d = self.built(s, {"candidates.local.cue": "package kb\n"})
        self.assert_fails(s.scan("dir", d), "site/data/candidates.local.cue: local names file")

    def test_dir_without_local_names_file_skips_with_note_in_ci(self):
        s = self.sandbox(local=False)
        d = self.built(s, {"entities.json": f"{WITHHELD}\n"})
        out = s.scan("dir", d, ci=True)
        self.assertEqual(out.returncode, 0, out.stderr)
        self.assertIn("names file absent", out.stderr)
        self.assert_no_leak(out)

    def test_dir_missing_directory_is_usage_error(self):
        s = self.sandbox()
        self.assertEqual(s.scan("dir", "site/data").returncode, 2)


if __name__ == "__main__":
    unittest.main()
