"""Tests for the shared cache root (ticket 42):
cd scripts && python3 -m unittest test_cache

Temp dirs only; the real $UNIFY_CACHE_DIR is never touched.
"""
import hashlib
import io
import json
import os
import pathlib
import shutil
import stat
import sys
import tempfile
import unittest
from contextlib import redirect_stderr
from datetime import datetime, timezone

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _cache  # noqa: E402

NOW = datetime(2026, 12, 9, 12, 0, tzinfo=timezone.utc)


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return path


def tree(base):
    """rel path -> bytes for every file under base (following the base link)."""
    base = pathlib.Path(os.path.realpath(base))
    return {str(p.relative_to(base)): p.read_bytes() for p in base.rglob("*") if p.is_file()}


class Tmp(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.root = self.tmp / "shared"
        self.lines = []

    def out(self, line):
        self.lines.append(line)

    def wt(self, name, files):
        repo = self.tmp / name
        for rel, data in files.items():
            write(repo / ".cache" / rel, data)
        repo.mkdir(exist_ok=True)
        return repo


class RootTest(Tmp):
    def test_env_and_default(self):
        self.assertEqual(_cache.root({_cache.ENV: str(self.root)}), self.root)
        self.assertEqual(_cache.root({}), pathlib.Path.home() / ".cache" / "unify-graph")
        self.assertEqual(_cache.root({_cache.ENV: "~/x"}), pathlib.Path.home() / "x")
        self.assertEqual(_cache.root({_cache.ENV: ""}), pathlib.Path.home() / ".cache" / "unify-graph")

    def test_cache_dir_creates_private_root(self):
        repo = self.wt("wt", {})
        got = _cache.cache_dir("sec", repo=repo, base=self.root)
        self.assertEqual(got, self.root / "sec")
        self.assertFalse(got.exists())
        self.assertEqual(stat.S_IMODE(self.root.stat().st_mode), 0o700)

    def test_unlinked_worktree_falls_back_with_warning(self):
        repo = self.wt("wt", {"courtlistener/a.json": b"{}"})
        _cache._warned.discard("courtlistener")
        err = io.StringIO()
        with redirect_stderr(err):
            got = _cache.cache_dir("courtlistener", repo=repo, base=self.root)
        self.assertEqual(got, repo / ".cache" / "courtlistener")
        self.assertIn("just cache-link", err.getvalue())
        # a cache the worktree does not have goes to the shared root
        self.assertEqual(_cache.cache_dir("sec", repo=repo, base=self.root), self.root / "sec")

    def test_shared_copy_wins_over_legacy(self):
        repo = self.wt("wt", {"exposed/a.csv": b"old"})
        (self.root / "exposed").mkdir(parents=True)
        _cache._warned.discard("exposed")
        err = io.StringIO()
        with redirect_stderr(err):
            got = _cache.cache_dir("exposed", repo=repo, base=self.root)
        self.assertEqual(got, self.root / "exposed")
        self.assertIn("is NOT used", err.getvalue())  # the unmerged copy is not silently ignored

    def test_display_hides_home(self):
        self.assertEqual(_cache.display(pathlib.Path.home() / "a"), "~/a")
        self.assertEqual(_cache.display("/opt/x"), "/opt/x")


class LinkTest(Tmp):
    def test_two_worktrees_share_one_copy(self):
        a = self.wt("wt-a", {"doj-ocr/d.parquet": b"P" * 100, "exposed/p.csv": b"one"})
        b = self.wt("wt-b", {"doj-ocr/d.parquet": b"P" * 100, "exposed/p.csv": b"two",
                             "sec/x.cache": b"s"})
        before = {**{"a/" + k: v for k, v in tree(a / ".cache").items()},
                  **{"b/" + k: v for k, v in tree(b / ".cache").items()}}

        self.assertEqual(_cache.link(a, self.root, NOW, self.out), 0)
        self.assertEqual(_cache.link(b, self.root, NOW, self.out), 0)

        for repo in (a, b):
            self.assertTrue((repo / ".cache").is_symlink())
            self.assertEqual((repo / ".cache").resolve(), self.root.resolve())
        got = tree(self.root)
        self.assertEqual(got["doj-ocr/d.parquet"], b"P" * 100)     # one copy
        self.assertEqual(got["exposed/p.csv"], b"one")             # first one in stays
        self.assertEqual(got["conflicts/wt-b-20261209T120000Z/exposed/p.csv"], b"two")
        self.assertEqual(got["sec/x.cache"], b"s")
        # nothing lost: every distinct (content) survives
        self.assertEqual(set(before.values()), set(got.values()))
        self.assertTrue(any("CONFLICT exposed/p.csv" in ln for ln in self.lines))
        self.assertTrue(any("1 byte-identical duplicates" in ln for ln in self.lines))
        self.assertEqual(stat.S_IMODE(self.root.stat().st_mode), 0o700)

    def test_idempotent(self):
        a = self.wt("wt-a", {"faa/z.zip": b"z"})
        self.assertEqual(_cache.link(a, self.root, NOW, self.out), 0)
        snap = tree(self.root)
        self.assertEqual(_cache.link(a, self.root, NOW, self.out), 0)
        self.assertEqual(tree(self.root), snap)
        self.assertIn("already linked", self.lines[-1])

    def test_no_cache_yet_just_links(self):
        a = self.wt("wt-a", {})
        self.assertEqual(_cache.link(a, self.root, NOW, self.out), 0)
        self.assertTrue((a / ".cache").is_symlink())

    def test_foreign_symlink_left_alone(self):
        other = self.wt("other", {"oversight/t.txt": b"t"})
        a = self.wt("wt-a", {})
        (a / ".cache").symlink_to(other / ".cache")
        self.assertEqual(_cache.link(a, self.root, NOW, self.out), 1)
        self.assertEqual(os.readlink(a / ".cache"), str(other / ".cache"))
        self.assertEqual(tree(other / ".cache"), {"oversight/t.txt": b"t"})
        self.assertFalse((self.root / "oversight").exists())
        # once the owner is linked, the chained link resolves to the root and is made direct
        self.assertEqual(_cache.link(other, self.root, NOW, self.out), 0)
        self.assertEqual(_cache.link(a, self.root, NOW, self.out), 0)
        self.assertEqual(os.readlink(a / ".cache"), str(self.root))

    def test_inner_symlinks_moved_not_followed(self):
        outside = write(self.tmp / "outside" / "f", b"keep")
        a = self.wt("wt-a", {"oversight/real.txt": b"r"})
        (a / ".cache" / "oversight" / "ln").symlink_to(outside.parent)
        self.assertEqual(_cache.link(a, self.root, NOW, self.out), 0)
        self.assertTrue((self.root / "oversight" / "ln").is_symlink())
        self.assertEqual(outside.read_bytes(), b"keep")

    def test_root_inside_worktree_cache_refused(self):
        a = self.wt("wt-a", {"x/y": b"1"})
        self.assertEqual(_cache.link(a, a / ".cache" / "inner", NOW, self.out), 1)
        self.assertEqual(tree(a / ".cache"), {"x/y": b"1"})


class StatusTest(Tmp):
    def test_rows_and_pins(self):
        data = b"csv-bytes"
        write(self.root / "exposed" / "persons-2026-12-09.csv", data)
        write(self.root / "exposed" / "persons-2026-12-09.json",
              json.dumps({"sha256": hashlib.sha256(data).hexdigest()}).encode())
        write(self.root / "sec" / "a.cache", b"x" * 2048)
        write(self.root / "doj-rescan" / "f.csv.gz", b"wrong")
        self.root.chmod(0o700)
        pins = dict(_cache.PIN_CHECKS)
        pins["doj-rescan"] = lambda p: _cache._pin_file(p, "f.csv.gz", "0" * 64)
        rc = _cache.status(repo=self.wt("wt", {}), base=self.root, out=self.out, pins=pins)
        text = "\n".join(self.lines)
        self.assertEqual(rc, 1)  # doj-rescan mismatch
        self.assertIn("sidecar ok (1 file)", text)
        self.assertIn("no pin", text)
        self.assertIn("MISMATCH: f.csv.gz", text)
        self.assertIn("2.0K", text)
        self.assertIn("missing: run `just cache-link`", text)
        self.assertNotIn("csv-bytes", text)

    def test_missing_root(self):
        rc = _cache.status(repo=self.wt("wt", {}), base=self.root, out=self.out)
        self.assertEqual(rc, 0)
        self.assertIn("does not exist", self.lines[0])


class Unlinked(unittest.TestCase):
    """cache-status lists other worktrees whose .cache is a real directory (ticket 62)."""

    def test_lists_real_dirs_only(self):
        import subprocess
        with tempfile.TemporaryDirectory() as d:
            d = pathlib.Path(d)
            env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid",
                       GIT_COMMITTER_NAME="t", GIT_COMMITTER_EMAIL="t@example.invalid")
            g = lambda *a: subprocess.run(["git", *a], cwd=d / "main", env=env, check=True,
                                          capture_output=True)
            (d / "main").mkdir()
            g("init", "-q")
            g("commit", "-q", "--allow-empty", "-m", "x")
            g("worktree", "add", "-q", "--detach", str(d / "wt1"))
            g("worktree", "add", "-q", "--detach", str(d / "wt2"))
            (d / "wt1/.cache/exposed").mkdir(parents=True)
            (d / "wt1/.cache/exposed/a.csv").write_text("x")
            (d / "root").mkdir()
            (d / "wt2/.cache").symlink_to(d / "root")
            rows = _cache.unlinked_worktrees(d / "main")
            self.assertEqual([(r[0].name, r[1]) for r in rows], [("wt1", ["exposed"])])
            lines = []
            _cache._report_unlinked(d / "root", lines.append, d / "main")
            self.assertIn("only copy of: exposed", lines[1])


class Venv(unittest.TestCase):
    """just setup's shared venv (ticket 59): built once per requirements, linked as .venv."""

    def test_build_link_and_idempotent(self):
        calls = []

        class R:
            returncode = 0

        def run(cmd):
            calls.append(cmd)
            if "venv" in cmd:
                (pathlib.Path(cmd[-1]) / "bin").mkdir(parents=True, exist_ok=True)
            return R()

        with tempfile.TemporaryDirectory() as d:
            d = pathlib.Path(d)
            repo, base = d / "repo", d / "root"
            repo.mkdir()
            (repo / "requirements.txt").write_text("networkx==3.7\n")
            out = []
            self.assertEqual(_cache.venv(repo, base, out.append, python="py", run=run), 0)
            self.assertEqual(len(calls), 2)
            self.assertEqual((repo / ".venv").resolve(), (base / "venv").resolve())
            self.assertEqual(_cache.venv(repo, base, out.append, python="py", run=run), 0)
            self.assertEqual(len(calls), 2)                      # current: no rebuild
            (repo / "requirements.txt").write_text("networkx==3.8\n")
            _cache.venv(repo, base, out.append, python="py", run=run)
            self.assertEqual(len(calls), 4)                      # requirements changed

    def test_real_venv_dir_left_alone(self):
        class R:
            returncode = 0
        with tempfile.TemporaryDirectory() as d:
            d = pathlib.Path(d)
            repo = d / "repo"
            (repo / ".venv").mkdir(parents=True)
            (repo / "requirements.txt").write_text("")
            out = []
            _cache.venv(repo, d / "root", out.append, python="py", run=lambda c: R())
            self.assertFalse((repo / ".venv").is_symlink())
            self.assertIn("left alone", out[-1])


if __name__ == "__main__":
    unittest.main()
