#!/usr/bin/env python3
"""Start work on a ticket in its own locked worktree (ticket 83).

    just start NN [slug]

1. Refuses when .claude/worktrees/tNN exists, or when any worktree's lock
   reason names "ticket NN": another session is working there.
2. Claims the ticket (scripts/claim_ticket.py claim NN; refused if someone,
   or another session under your CLAIM_AS, holds it).
3. Creates .claude/worktrees/tNN on branch ticket/NN-<slug> from forgejo/main
   and locks it with the reason "ticket NN (<CLAIM_AS>)", so `just worktrees`
   shows it as in use and `git worktree remove` refuses it.
4. Runs `just setup` there.

When the work has landed: `git worktree unlock <path>` and remove it
(`just worktrees --prune` lists it as done once unlocked).
"""
from __future__ import annotations

import argparse
import getpass
import os
import pathlib
import re
import socket
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent


def git(*args, cwd=None, check=True):
    r = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)
    if check and r.returncode:
        raise SystemExit(f"start: git {' '.join(args)} failed: {r.stderr.strip()}")
    return r.stdout


def main_root(cwd=None) -> pathlib.Path:
    common = pathlib.Path(git("rev-parse", "--path-format=absolute", "--git-common-dir", cwd=cwd).strip())
    return common.parent


def lock_holders(num, cwd=None):
    """Worktrees whose lock reason names this ticket."""
    out, cur = [], {}
    for line in git("worktree", "list", "--porcelain", cwd=cwd).splitlines() + [""]:
        if line.startswith("worktree "):
            cur = {"path": line[9:]}
        elif line.startswith("locked"):
            cur["locked"] = line[7:].strip()
        elif not line and cur:
            if re.search(rf"\bticket {int(num)}\b", cur.get("locked") or ""):
                out.append(cur["path"])
            cur = {}
    return out


def main(argv=None, run=subprocess.run, cwd=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ticket", help="ticket number, e.g. 83")
    ap.add_argument("slug", nargs="?", default="work")
    ap.add_argument("--remote", default="forgejo")
    ap.add_argument("--no-setup", action="store_true", help=argparse.SUPPRESS)
    a = ap.parse_args(argv)
    if not a.ticket.isdigit():
        ap.error("ticket must be a number")
    num = f"{int(a.ticket):02d}"
    by = os.environ.get("CLAIM_AS") or f"{getpass.getuser()}@{socket.gethostname()}"
    root = main_root(cwd)
    wt = root / ".claude" / "worktrees" / f"t{num}"
    if wt.exists():
        sys.exit(f"start: {wt} exists; another session may be working there. "
                 "Stop, or remove it once its work has landed.")
    held = lock_holders(num, cwd)
    if held:
        sys.exit(f"start: ticket {num} is locked in {held[0]}; another session is working there.")
    r = run([sys.executable, "-I", str(HERE / "claim_ticket.py"), "claim", num, "--remote", a.remote],
            cwd=root)
    if r.returncode:
        sys.exit(r.returncode)
    branch = f"ticket/{num}-{a.slug}"
    git("fetch", "-q", a.remote, "main", cwd=root)
    git("worktree", "add", "-q", "-b", branch, str(wt), f"{a.remote}/main", cwd=root)
    git("worktree", "lock", "--reason", f"ticket {int(num)} ({by})", str(wt), cwd=root)
    print(f"start: {wt} on {branch}, locked as ticket {int(num)} ({by})")
    if not a.no_setup:
        r = run(["just", "setup"], cwd=wt)
        if r.returncode:
            sys.exit(r.returncode)
    return 0


if __name__ == "__main__":
    sys.exit(main())
