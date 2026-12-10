#!/usr/bin/env python3
"""Report this repo's worktrees and prune the finished ones (ticket 68).

  just worktrees            report only
  just worktrees --prune    remove the "done" ones after a y/N prompt
  python3 -I scripts/worktrees.py [--prune [--yes]] [--remote forgejo --branch main]

Each linked worktree (the main checkout is never listed) falls in one group:
  done      HEAD is on forgejo/main, nothing uncommitted or untracked (setup
            links from `just setup` don't count and are unlinked first), not
            locked, not the current directory: safe to remove
  locked    `git worktree lock`ed, usually by a live session (reason shown)
  dirty     uncommitted or untracked files (count shown)
  unpushed  HEAD is on no forgejo branch: commits exist only here
  open      pushed to a forgejo branch but not on main yet
Pruning runs `git worktree remove` (never --force) on "done" worktrees only,
so git itself refuses anything with changes. Branches are left alone.
"""
from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path


# Links `just setup` makes; an older checkout's .gitignore may not cover them as
# symlinks, so they show as untracked. They are not work, and deleting a link
# never touches its target.
SETUP_LINKS = (".cache", ".venv", ".kb/candidates.local.cue")


def setup_link(path: Path, rel: str) -> bool:
    return rel.rstrip("/") in SETUP_LINKS and (path / rel.rstrip("/")).is_symlink()


def git(*args, cwd=None):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True)


def worktrees():
    """[(path, head, locked reason or None)], linked worktrees only."""
    out, cur = [], {}
    for line in git("worktree", "list", "--porcelain").stdout.splitlines() + [""]:
        if not line:
            if cur:
                out.append(cur)
            cur = {}
        elif line.startswith("worktree "):
            cur["path"] = Path(line[9:])
        elif line.startswith("HEAD "):
            cur["head"] = line[5:]
        elif line.startswith("locked"):
            cur["locked"] = line[7:].strip() or "locked"
        elif line == "prunable" or line.startswith("prunable "):
            cur["prunable"] = True
    return [(w["path"], w.get("head"), w.get("locked")) for w in out[1:] if not w.get("prunable")]


def classify(path, head, locked, main_ref, remote):
    if locked:
        return "locked", locked
    st = git("status", "--porcelain", cwd=path)
    if st.returncode:
        return "dirty", "status failed"
    n = len([ln for ln in st.stdout.splitlines()
             if ln.strip() and not (ln.startswith("?? ") and setup_link(path, ln[3:]))])
    if n:
        return "dirty", f"{n} changed/untracked"
    if git("merge-base", "--is-ancestor", head, main_ref).returncode == 0:
        if Path.cwd().resolve().is_relative_to(path.resolve()):
            return "open", "current directory"
        return "done", "on main"
    on = git("branch", "-r", "--contains", head, "--list", f"{remote}/*").stdout.split()
    return ("open", on[0]) if on else ("unpushed", "commits only here")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--prune", action="store_true")
    ap.add_argument("--yes", action="store_true", help="with --prune: no prompt")
    ap.add_argument("--remote", default="forgejo")
    ap.add_argument("--branch", default="main")
    args = ap.parse_args(argv)
    git("fetch", "-q", args.remote)
    main_ref = f"{args.remote}/{args.branch}"
    rows = [(p, *classify(p, h, lk, main_ref, args.remote)) for p, h, lk in worktrees()]
    order = ["done", "locked", "dirty", "unpushed", "open"]
    home = str(Path.home())
    for group in order:
        members = [r for r in rows if r[1] == group]
        if not members:
            continue
        print(f"{group} ({len(members)})")
        for p, _, why in members:
            shown = str(p).replace(home, "~", 1)
            print(f"  {shown}  {why}")
    done = [r[0] for r in rows if r[1] == "done"]
    print("summary: " + ", ".join(f"{g} {sum(r[1] == g for r in rows)}" for g in order))
    if not args.prune:
        if done:
            print(f"`just worktrees --prune` removes the {len(done)} done worktree(s)")
        return 0
    if not done:
        return 0
    if not args.yes:
        if not sys.stdin.isatty():
            print("worktrees: --prune needs a terminal to confirm, or --yes", file=sys.stderr)
            return 1
        if input(f"remove {len(done)} done worktree(s)? [y/N] ").strip().lower() != "y":
            return 0
    failed = 0
    for p in done:
        for rel in SETUP_LINKS:
            if (p / rel).is_symlink():
                (p / rel).unlink()
        r = git("worktree", "remove", str(p))
        if r.returncode:
            failed += 1
            print(f"worktrees: kept {p}: {r.stderr.strip()}", file=sys.stderr)
    print(f"worktrees: removed {len(done) - failed}, kept {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
