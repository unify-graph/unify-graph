#!/usr/bin/env python3
"""Land the current worktree's work on forgejo/main (ticket 68).

  just land                 merge forgejo/main in, check, push HEAD:main
  python3 -I scripts/land.py [--no-check] [--retries N]

Steps, from the worktree whose HEAD holds the work (a branch or detached):
  1. refuse if tracked files have uncommitted changes, or HEAD adds nothing;
  2. fetch, then merge forgejo/main into HEAD (skipped when HEAD already
     contains it). A conflict confined to generated ticket tables
     (docs/tasks/*/README.md) is resolved the documented way: take either
     side, `ticket_table.py --fix`, commit. Any other conflict aborts the
     merge and stops;
  3. run `just check` on the merged tree;
  4. push HEAD:main as a fast-forward. If main moved meanwhile, go back to 2
     (merge again, check again), up to --retries times.

It never deletes a worktree, branch or file, and on any failure it exits 1
with the worktree as it was (after an aborted merge: as before the merge), so
nothing that follows in a shell chain should clean up on a failed land.
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys

TABLE_RE = re.compile(r"^docs/tasks/[^/]+/README\.md$")


class Stop(Exception):
    pass


def git(*args, check=True):
    r = subprocess.run(["git", *args], capture_output=True, text=True)
    if check and r.returncode:
        raise Stop(f"git {' '.join(args)}: {r.stderr.strip() or r.stdout.strip()}")
    return r


def say(msg):
    print(f"land: {msg}", file=sys.stderr)


def preflight(remote, branch):
    if git("status", "--porcelain", "--untracked-files=no").stdout.strip():
        raise Stop("tracked files have uncommitted changes; commit them first")
    git("fetch", "-q", remote, branch)
    ahead = git("rev-list", "--count", f"{remote}/{branch}..HEAD").stdout.strip()
    if ahead == "0":
        raise Stop(f"HEAD adds nothing to {remote}/{branch}")


def merge(remote, branch, root):
    """Merge remote/branch into HEAD. Returns True if the tree changed."""
    target = f"{remote}/{branch}"
    if git("merge-base", "--is-ancestor", target, "HEAD", check=False).returncode == 0:
        return False
    r = git("merge", "--no-edit", "-q", target, check=False)
    if r.returncode == 0:
        return True
    conflicted = git("diff", "--name-only", "--diff-filter=U").stdout.split()
    other = [p for p in conflicted if not TABLE_RE.match(p)]
    if not conflicted or other:
        git("merge", "--abort", check=False)
        raise Stop("merge conflict outside the ticket tables, merge aborted: "
                   + ", ".join(other or ["(merge failed: " + r.stderr.strip() + ")"]))
    for p in conflicted:
        git("checkout", "--theirs", "--", p)
    fix = subprocess.run([sys.executable, "-I", f"{root}/scripts/ticket_table.py", "--fix"],
                         capture_output=True, text=True)
    if fix.returncode:
        git("merge", "--abort", check=False)
        raise Stop(f"ticket_table.py --fix failed, merge aborted: {fix.stderr.strip()}")
    git("add", "--", *conflicted)
    git("commit", "--no-edit", "-q")
    say(f"resolved ticket-table conflict in {', '.join(conflicted)}")
    return True


def run_check(cmd):
    say(f"running {cmd}")
    if subprocess.run(cmd, shell=True).returncode:
        raise Stop(f"`{cmd}` failed on the merged tree; nothing pushed")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--remote", default="forgejo")
    ap.add_argument("--branch", default="main")
    ap.add_argument("--check-cmd", default="just check")
    ap.add_argument("--no-check", action="store_true", help="skip the check (tests only)")
    ap.add_argument("--retries", type=int, default=3)
    args = ap.parse_args(argv)
    try:
        root = git("rev-parse", "--show-toplevel").stdout.strip()
        preflight(args.remote, args.branch)
        checked = None
        for attempt in range(1, args.retries + 1):
            git("fetch", "-q", args.remote, args.branch)
            merge(args.remote, args.branch, root)
            head = git("rev-parse", "HEAD").stdout.strip()
            if not args.no_check and checked != head:
                run_check(args.check_cmd)
                checked = head
            r = git("push", "-q", args.remote, f"HEAD:refs/heads/{args.branch}", check=False)
            if r.returncode == 0:
                print(f"land: landed {head[:10]} on {args.remote}/{args.branch}")
                return 0
            if "non-fast-forward" not in r.stderr and "fetch first" not in r.stderr \
                    and "rejected" not in r.stderr:
                raise Stop(f"push failed: {r.stderr.strip()}")
            say(f"{args.remote}/{args.branch} moved; merging again (attempt {attempt})")
        raise Stop(f"{args.remote}/{args.branch} kept moving; tried {args.retries} times")
    except Stop as e:
        say(str(e))
        return 1


if __name__ == "__main__":
    sys.exit(main())
