"""Ticket 61: publish_preflight's verdict, offline. Synthetic SHAs only.

Run: cd scripts && python3 -m unittest test_publish_preflight
"""
import contextlib
import io
import os
import pathlib
import tempfile
import unittest
from unittest import mock

import publish_preflight as pp

A, B = "a" * 40, "b" * 40


class Verdict(unittest.TestCase):
    def test_all_404_is_go(self):
        self.assertEqual(pp.verdict([(1, A), (2, B)], lambda s: 404), (True, [], []))

    def test_any_200_is_no_go(self):
        go, served, unknown = pp.verdict([(1, A), (2, B)], {A: 404, B: 200}.get)
        self.assertEqual((go, served, unknown), (False, [2], []))

    def test_unknown_status_is_no_go(self):
        go, _, unknown = pp.verdict([(1, A)], lambda s: 429)
        self.assertFalse(go)
        self.assertEqual(unknown, [(1, 429)])


class ListFile(unittest.TestCase):
    def test_comments_and_malformed(self):
        with tempfile.TemporaryDirectory() as d:
            f = pathlib.Path(d) / "s.txt"
            f.write_text(f"# header\n{A}\n\n{B}  # note\n")
            self.assertEqual(pp.load_shas(f), [(2, A), (4, B)])
            f.write_text("abc123\n")
            with self.assertRaises(SystemExit):
                pp.load_shas(f)


class Main(unittest.TestCase):
    def run_main(self, shas_text, repo_status, commit_status, token="t"):
        with tempfile.TemporaryDirectory() as d:
            if shas_text is not None:
                (pathlib.Path(d) / "sensitive-shas.txt").write_text(shas_text)
            out, err = io.StringIO(), io.StringIO()
            with mock.patch.dict(os.environ, {"UNIFY_PUBLISH_RULES": d}), \
                    mock.patch.object(pp, "anon_status",
                                      lambda repo, sha="": commit_status if sha else repo_status), \
                    mock.patch.object(pp, "auth_status", lambda repo, sha, tok: commit_status), \
                    mock.patch.object(pp, "owner_token", lambda repo: token), \
                    contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
                rc = pp.main(["--repo", "o/r"])
            return rc, out.getvalue() + err.getvalue()

    def test_public_clean_is_go_and_never_prints_a_sha(self):
        rc, text = self.run_main(f"{A}\n{B}\n", 200, 404)
        self.assertEqual(rc, 0)
        self.assertIn("GO", text)
        self.assertNotIn(A, text)

    def test_public_served_is_no_go(self):
        rc, text = self.run_main(f"{A}\n", 200, 200)
        self.assertEqual(rc, 1)
        self.assertIn("NO-GO", text)
        self.assertNotIn(A, text)

    def test_private_uses_owner_view(self):
        self.assertEqual(self.run_main(f"{A}\n", 404, 200)[0], 1)
        self.assertEqual(self.run_main(f"{A}\n", 404, 404)[0], 0)

    def test_private_without_token_is_no_go(self):
        rc, text = self.run_main(f"{A}\n", 404, 404, token=None)
        self.assertEqual(rc, 1)
        self.assertIn("not public", text)

    def test_missing_or_empty_list_is_no_go(self):
        self.assertEqual(self.run_main(None, 200, 404)[0], 1)
        self.assertEqual(self.run_main("# none\n", 200, 404)[0], 1)


if __name__ == "__main__":
    unittest.main()
