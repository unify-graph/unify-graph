#!/usr/bin/env python3
"""Start work on a ticket in its own locked worktree (ticket 83).

    just start NN [slug]
    just start-new SLUG "Title"     reserve the next number, then start it

1. Refuses when .claude/worktrees/tNN exists, or when any worktree's lock
   reason names "ticket NN": another session is working there.
2. A ticket on the remote's main is claimed (scripts/claim_ticket.py claim NN;
   refused if someone, or another session under your CLAIM_AS, holds it).
   A ticket not on main yet must be reserved under your CLAIM_AS (`just
   new-ticket` / `start-new`; ticket 87): the reservation is the claim, since
   nobody else can claim a ticket that is not on main. Its stub is written
   into the new worktree, and the slug defaults to the reservation's.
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


def on_main(num, remote, cwd=None):
    names = git("ls-tree", "-r", "--name-only", f"{remote}/main", "--", "docs/tasks", cwd=cwd).splitlines()
    return any(re.search(rf"/issues/{num}-[^/]+\.md$", n) for n in names)


def main_slug(num, remote, cwd=None):
    """The slug of ticket NN's file on the remote's main, or None."""
    for n in git("ls-tree", "-r", "--name-only", f"{remote}/main", "--", "docs/tasks", cwd=cwd).splitlines():
        m = re.search(rf"/issues/{num}-([^/]+)\.md$", n)
        if m:
            return m.group(1)
    return None


def reservation(num, remote, cwd=None):
    """(feature dir under docs/tasks, {Slug, Title, Reserved-by}) or None."""
    git("fetch", "-q", remote, "claims", cwd=cwd, check=False)
    ref = f"{remote}/claims"
    for path in git("ls-tree", "-r", "--name-only", ref, cwd=cwd, check=False).splitlines():
        m = re.match(rf"^([^/]+)/reserved/{num}$", path)
        if m:
            text = git("show", f"{ref}:{path}", cwd=cwd)
            rec = dict(ln.split(": ", 1) for ln in text.splitlines() if ": " in ln)
            return f"docs/tasks/{m.group(1)}", rec
    return None


def write_reserved_stub(wt, feat, num, rec):
    sys.path.insert(0, str(HERE))
    import claim_ticket
    path = f"{feat}/issues/{num}-{rec['Slug']}.md"
    old = os.getcwd()
    os.chdir(wt)
    try:
        return path, claim_ticket.write_stub(path, claim_ticket.stub(num, rec.get("Title") or rec["Slug"]))
    finally:
        os.chdir(old)


def main(argv=None, run=subprocess.run, cwd=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("ticket", help="ticket number, e.g. 83")
    ap.add_argument("slug", nargs="?")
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
    git("fetch", "-q", a.remote, "main", cwd=root)
    reserved = None
    if on_main(num, a.remote, cwd=root):
        r = run([sys.executable, "-I", str(HERE / "claim_ticket.py"), "claim", num, "--remote", a.remote],
                cwd=root)
        if r.returncode:
            sys.exit(r.returncode)
    else:
        reserved = reservation(num, a.remote, cwd=root)
        if reserved is None:
            sys.exit(f"start: ticket {num} is not on {a.remote}/main and not reserved; "
                     "file it with `just start-new SLUG \"Title\"`")
        holder = reserved[1].get("Reserved-by", "").split(" (")[0]
        if holder != by:
            sys.exit(f"start: ticket {num} is reserved by {holder}, not {by}")
    slug = a.slug or (reserved[1]["Slug"] if reserved else main_slug(num, a.remote, cwd=root) or "work")
    branch = f"ticket/{num}-{slug}"
    git("worktree", "add", "-q", "-b", branch, str(wt), f"{a.remote}/main", cwd=root)
    git("worktree", "lock", "--reason", f"ticket {int(num)} ({by})", str(wt), cwd=root)
    print(f"start: {wt} on {branch}, locked as ticket {int(num)} ({by})")
    if reserved:
        path, note = write_reserved_stub(wt, reserved[0], num, reserved[1])
        print(f"start: {path}: {note}")
    if not a.no_setup:
        r = run(["just", "setup"], cwd=wt)
        if r.returncode:
            sys.exit(r.returncode)
    return 0


if __name__ == "__main__":
    sys.exit(main())
