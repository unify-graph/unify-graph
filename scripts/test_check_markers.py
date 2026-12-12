"""Tests for scripts/check_markers.py (ticket 82): cd scripts && python3 -m unittest test_check_markers

Markers are built by concatenation so this file never holds one in column 0.
"""
import os
import pathlib
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_markers as cm  # noqa: E402

OURS = "<" * 7 + " HEAD"
BASE = "|" * 7 + " merged common ancestors"
SEP = "=" * 7
THEIRS = ">" * 7 + " forgejo/main"


class Markers(unittest.TestCase):
    def setUp(self):
        self.root = pathlib.Path(tempfile.mkdtemp())
        subprocess.run(["git", "init", "-q", str(self.root)], check=True)

    def check(self, files):
        for name, content in files.items():
            p = self.root / name
            p.parent.mkdir(parents=True, exist_ok=True)
            if isinstance(content, bytes):
                p.write_bytes(content)
            else:
                p.write_text(content)
        subprocess.run(["git", "-C", str(self.root), "add", "-A"], check=True)
        return list(cm.problems(self.root))

    def test_clean_file_ok(self):
        self.assertEqual(self.check({"a.txt": "hello\nworld\n"}), [])

    def test_full_conflict_reports_each_line(self):
        text = "\n".join(["x", OURS, "a", SEP, "b", THEIRS, "y"]) + "\n"
        self.assertEqual(self.check({"justfile": text}),
                         ["justfile:2", "justfile:4", "justfile:6"])

    def test_diff3_base_marker(self):
        text = "\n".join([OURS, "a", BASE, "o", SEP, "b", THEIRS]) + "\n"
        self.assertEqual(self.check({"site/index.html": text}),
                         [f"site/index.html:{n}" for n in (1, 3, 5, 7)])

    def test_bare_marker_lines_without_label(self):
        text = "\n".join(["<" * 7, "a", SEP, "b", ">" * 7]) + "\n"
        self.assertEqual(len(self.check({"a.cue": text})), 3)

    def test_lone_outer_marker_fails(self):
        self.assertEqual(self.check({"a.md": "text\n" + THEIRS + "\n"}), ["a.md:2"])

    def test_setext_heading_ok(self):
        self.assertEqual(self.check({"doc.md": "Title\n" + SEP + "\n\nbody\n"}), [])

    def test_separator_flagged_when_outer_marker_present(self):
        text = "Title\n" + SEP + "\nbody\n" + OURS + "\n"
        self.assertEqual(self.check({"doc.md": text}), ["doc.md:2", "doc.md:4"])

    def test_marker_not_in_column_zero_ok(self):
        text = "  " + OURS + "\nx = '" + THEIRS + "'\n"
        self.assertEqual(self.check({"a.py": text}), [])

    def test_longer_run_ok(self):
        # eight characters is not a marker (e.g. a rule of '<' or '=' signs)
        text = "<" * 8 + "\n" + "=" * 8 + "\n" + ">" * 8 + " x\n"
        self.assertEqual(self.check({"a.txt": text}), [])

    def test_crlf_lines(self):
        text = "\r\n".join(["x", OURS, "a", SEP, "b", THEIRS]) + "\r\n"
        self.assertEqual(len(self.check({"a.txt": text})), 3)

    def test_binary_skipped(self):
        data = b"\x00\x01" + ("\n" + OURS + "\n").encode()
        self.assertEqual(self.check({"img.png": data}), [])

    def test_untracked_file_ignored(self):
        self.check({"a.txt": "ok\n"})
        (self.root / "loose.txt").write_text(OURS + "\n")
        self.assertEqual(list(cm.problems(self.root)), [])

    def test_symlink_and_deleted_file_skipped(self):
        self.check({"a.txt": "ok\n", "gone.txt": "ok\n"})
        os.symlink("/nonexistent/target", self.root / "link")
        subprocess.run(["git", "-C", str(self.root), "add", "link"], check=True)
        (self.root / "gone.txt").unlink()
        self.assertEqual(list(cm.problems(self.root)), [])

    def test_main_exit_code(self):
        self.check({"a.txt": OURS + "\n"})
        self.assertEqual(cm.main(["--root", str(self.root)]), 1)
        (self.root / "a.txt").write_text("fixed\n")
        self.assertEqual(cm.main(["--root", str(self.root)]), 0)


if __name__ == "__main__":
    unittest.main()
