"""Tests for scripts/ticket_table.py (ticket 44): cd scripts && python3 -m unittest test_ticket_table"""
import pathlib
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import ticket_table as tt  # noqa: E402

SCRIPT = pathlib.Path(__file__).resolve().parent / "ticket_table.py"


def ticket(num, title, status, blocked="—"):
    return f"# {num} — {title}\n\nType: task\nStatus: {status}\nBlocked by: {blocked}\n\n## What\n"


README = f"# Feature\n\nIntro.\n\n{tt.BEGIN}\n{tt.END}\n\nAfter.\n"


class Render(unittest.TestCase):
    def test_rows_sorted_by_number(self):
        out = tt.render({"10-b.md": ticket("10", "B", "done"),
                         "02-a.md": ticket("02", "A", "ready-for-agent", "10")})
        rows = out.splitlines()[2:]
        self.assertEqual(rows[0], "| 02 | [A](issues/02-a.md) | task | ready-for-agent | 10 |")
        self.assertEqual(rows[1], "| 10 | [B](issues/10-b.md) | task | done | — |")

    def test_pipe_in_title_is_escaped(self):
        out = tt.render({"01-x.md": ticket("01", "A | B", "done")})
        self.assertIn("[A \\| B]", out)

    def test_missing_fields_show_dash(self):
        out = tt.render({"01-x.md": "# 01 — X\n"})
        self.assertIn("| 01 | [X](issues/01-x.md) | — | — | — |", out)

    def test_update_keeps_text_around_markers(self):
        new = tt.update_readme(README, {"01-x.md": ticket("01", "X", "done")})
        self.assertTrue(new.startswith("# Feature\n\nIntro.\n\n" + tt.BEGIN + "\n| # |"))
        self.assertTrue(new.endswith(tt.END + "\n\nAfter.\n"))
        self.assertEqual(tt.update_readme(new, {"01-x.md": ticket("01", "X", "done")}), new)

    def test_no_markers_returns_none(self):
        self.assertIsNone(tt.update_readme("# Feature\n", {}))


class Cli(unittest.TestCase):
    def setUp(self):
        self.root = pathlib.Path(tempfile.mkdtemp())
        self.feat = self.root / "docs/tasks/feat"
        (self.feat / "issues").mkdir(parents=True)
        (self.feat / "issues/01-x.md").write_text(ticket("01", "X", "ready-for-agent"))
        (self.feat / "README.md").write_text(README)

    def run_cli(self, *args):
        return subprocess.run([sys.executable, "-I", str(SCRIPT), "--root", str(self.root), *args],
                              capture_output=True, text=True)

    def test_stale_fails_fix_repairs(self):
        r = self.run_cli()
        self.assertEqual(r.returncode, 1)
        self.assertIn("stale: docs/tasks/feat/README.md", r.stderr)
        self.assertEqual(self.run_cli("--fix").returncode, 0)
        self.assertEqual(self.run_cli().returncode, 0)

    def test_status_edit_without_regenerating_fails(self):
        self.run_cli("--fix")
        p = self.feat / "issues/01-x.md"
        p.write_text(p.read_text().replace("ready-for-agent", "done"))
        self.assertEqual(self.run_cli().returncode, 1)

    def test_live_legacy_claim_fails(self):
        # ticket 60: a pre-53 claim on an open ticket fails, a leftover on a done one doesn't
        p = self.feat / "issues/01-x.md"
        p.write_text(p.read_text().replace("Status: ready-for-agent",
                                           "Status: claimed\nClaimed-by: s (2026-01-01; was ready-for-agent)"))
        self.run_cli("--fix")
        r = self.run_cli()
        self.assertEqual(r.returncode, 1)
        self.assertIn("pre-53 claim line", r.stderr)
        p.write_text(p.read_text().replace("Status: claimed", "Status: ready-for-agent"))
        self.run_cli("--fix")
        self.assertEqual(self.run_cli().returncode, 1)     # Claimed-by on an open ticket
        p.write_text(p.read_text().replace("Status: ready-for-agent", "Status: done"))
        self.run_cli("--fix")
        self.assertEqual(self.run_cli().returncode, 0)     # leftover on a done ticket

    def test_readme_without_markers_is_ignored(self):
        (self.feat / "README.md").write_text("# Feature\n\nHand-kept table.\n")
        self.assertEqual(self.run_cli().returncode, 0)


if __name__ == "__main__":
    unittest.main()
