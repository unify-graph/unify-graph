"""Tests for the private wording check (ticket 73): cd scripts && python3 -m unittest test_private_terms

Each test builds a throwaway repo and a temp rules dir with SYNTHETIC terms; the
real publish rules are never read.
"""
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parent / "private_terms.py"
TERM = "Fakeword-Qx7"          # plain rule, matched case-insensitively
REGEX_HIT = "ticket-zz-4242"   # matched by the re: rule below (\d)
RULES = f"# a comment naming nothing\n\n{TERM.lower()}\nre:ticket-zz-\\d{{4}}\n"


class PrivateTerms(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="unify-private-terms-"))
        self.repo = self.root / "repo"
        self.rules = self.root / "rules"
        self.rules.mkdir()
        (self.rules / "private-terms.txt").write_text(RULES, encoding="utf-8")
        self.env = {"PATH": os.environ["PATH"], "HOME": str(self.root),
                    "GIT_CONFIG_NOSYSTEM": "1", "GIT_CONFIG_GLOBAL": os.devnull,
                    "GIT_AUTHOR_NAME": "T", "GIT_AUTHOR_EMAIL": "t@example.invalid",
                    "GIT_COMMITTER_NAME": "T", "GIT_COMMITTER_EMAIL": "t@example.invalid"}
        self.git("init", "-q", "--initial-branch=main", str(self.repo), cwd=self.root)

    def tearDown(self):
        shutil.rmtree(self.root, ignore_errors=True)

    def git(self, *args, cwd=None):
        return subprocess.run(["git", *args], cwd=cwd or self.repo, env=self.env,
                              capture_output=True, text=True, check=True)

    def commit(self, files):
        for path, text in files.items():
            f = self.repo / path
            f.parent.mkdir(parents=True, exist_ok=True)
            if text is None:
                f.unlink()
                self.git("rm", "-q", path)
            else:
                f.write_text(text, encoding="utf-8")
                self.git("add", path)
        self.git("commit", "-q", "--no-verify", "-m", "c")

    def run_check(self, rev="main"):
        r = subprocess.run([sys.executable, "-I", str(SCRIPT), rev, str(self.rules)],
                           cwd=self.repo, env=self.env, capture_output=True, text=True)
        out = r.stdout + r.stderr
        # Never the term, the regex hit, or the surrounding line text.
        for s in (TERM, TERM.lower(), TERM.upper(), REGEX_HIT, "SECRET-CONTEXT"):
            self.assertNotIn(s, out)
        return r

    def test_clean_tree_passes(self):
        self.commit({"README.md": "nothing to see\n"})
        r = self.run_check()
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(r.stderr, "")

    def test_plain_term_any_case_reports_file_line_only(self):
        self.commit({"docs/a.md": f"one\ntwo SECRET-CONTEXT {TERM.upper()} here\n",
                     "b.txt": "fine\n"})
        r = self.run_check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("docs/a.md:2", r.stderr)
        self.assertIn("1 hits", r.stderr)
        self.assertNotIn("b.txt", r.stderr)

    def test_regex_rule(self):
        self.commit({"x.py": f"a\nb\n# see {REGEX_HIT}\n"})
        r = self.run_check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("x.py:3", r.stderr)

    def test_counts_every_hit(self):
        self.commit({"a.md": f"{TERM}\nok\n{REGEX_HIT}\n", "b.md": TERM + "\n"})
        r = self.run_check()
        self.assertEqual(r.returncode, 1)
        for loc in ("a.md:1", "a.md:3", "b.md:1"):
            self.assertIn(loc, r.stderr)
        self.assertIn("3 hits", r.stderr)

    def test_tip_tree_only(self):
        # A term removed before the tip is history, which other rules cover.
        self.commit({"a.md": TERM + "\n"})
        self.commit({"a.md": "scrubbed\n"})
        self.assertEqual(self.run_check().returncode, 0)
        self.assertEqual(self.run_check("main~1").returncode, 1)

    def test_matching_path_is_not_printed(self):
        name = f"docs/{TERM.lower()}-notes.md"
        self.commit({name: f"clean line\n{TERM}\n"})
        r = self.run_check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("tree entry 1: path matches", r.stderr)
        self.assertIn("tree entry 1:2", r.stderr)
        self.assertIn("2 hits", r.stderr)

    def test_missing_wordlist_skips_with_note(self):
        (self.rules / "private-terms.txt").unlink()
        self.commit({"a.md": TERM + "\n"})
        r = self.run_check()
        self.assertEqual(r.returncode, 0)
        self.assertIn("skipped", r.stderr)

    def test_comments_and_blank_lines_ignored(self):
        (self.rules / "private-terms.txt").write_text("# readme\n\n   \n", encoding="utf-8")
        self.commit({"a.md": "# readme\n\nanything\n"})
        self.assertEqual(self.run_check().returncode, 0)

    def test_invalid_regex_fails_without_echoing_it(self):
        (self.rules / "private-terms.txt").write_text("re:([unclosed\n", encoding="utf-8")
        self.commit({"a.md": "x\n"})
        r = self.run_check()
        self.assertEqual(r.returncode, 1)
        self.assertIn("rule 1 is not a valid pattern", r.stderr)
        self.assertNotIn("unclosed", r.stderr)

    def test_bad_rev_is_usage_error(self):
        self.commit({"a.md": "x\n"})
        self.assertEqual(self.run_check("no-such-rev").returncode, 2)


if __name__ == "__main__":
    unittest.main()
