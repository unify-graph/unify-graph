#!/usr/bin/env python3
"""Merge a branch into an integration branch on Forgejo (ticket 41).

  stack.py BRANCH [ONTO] [--main] [--dry-run] [--keep]

The hand sequence this replaces was run about 23 times on 2026-12-09: fetch,
merge, `check_counts.py --fix`, `just check`, commit the figures, push, confirm
the result fast-forwards from forgejo/main. Site figures went stale after every
document merge because the fix step was skipped. Since ticket 44 the ticket
tables in docs/tasks/*/README.md are generated too (ticket_table.py --fix), and
every finished ticket branch and every claim on main rewrites a row of them.

Steps, all in a temporary worktree (the caller's checkout, index and branches
are never touched):

  1. fetch forgejo; BRANCH is forgejo/BRANCH (or the local branch if it is not
     on forgejo); ONTO starts from forgejo/ONTO if it exists, else forgejo/main.
     ONTO defaults to integration/<UTC date>.
  2. if ONTO lacks forgejo/main (claims land on main all day), merge main first.
  3. merge BRANCH. A conflict is resolved only when every conflicted file is a
     generated one and the two sides differ only in what step 4 regenerates:
       README.md, site/*.html   every hunk differs only in digits (figures)
       docs/tasks/*/README.md   the sides are equal outside the ticket table
     The integration side is kept and step 4 rebuilds it. Any other conflict
     is refused. (The merge of main in step 2 follows the same rule.)
  4. run scripts/check_counts.py --fix and scripts/ticket_table.py --fix (when
     present); commit any changes as one refresh commit.
  5. run `just check`; refuse on failure.
  6. push HEAD to forgejo/ONTO (never forced; never any other remote), check
     the result still descends from forgejo/main, print the fast-forward
     command. With --main, also push it to forgejo/main (fast-forward only).

On a refusal the worktree is left in place for inspection and its path is
printed. If BRANCH is already in ONTO (or in main, when ONTO does not exist yet)
and ONTO already has main, nothing happens.

--dry-run fetches and reports the plan (start point, whether main or BRANCH
need merging, which files would conflict) without a worktree or a push.
"""
from __future__ import annotations

import argparse
import fnmatch
import os
import re
import subprocess
import sys
import tempfile
from datetime import datetime, timezone

REMOTE = "forgejo"
MAIN = "main"
FIGURE_FILES = ("README.md", "site/*.html")  # the files check_counts.py --fix rewrites
TABLE_FILES = ("docs/tasks/*/README.md",)     # the files ticket_table.py --fix rewrites
CHECK_CMD = "just check"
FIX_CMD = (f"{sys.executable} -I scripts/check_counts.py --fix; if [ -f scripts/ticket_table.py ]; "
           f"then {sys.executable} -I scripts/ticket_table.py --fix; fi")
TABLE_RE = re.compile(r"<!-- ticket-table:begin.*?<!-- ticket-table:end -->", re.S)
CONFLICT_RE = re.compile(
    r"^<{7}(?: [^\n]*)?\n(.*?)^={7}\n(.*?)^>{7}(?: [^\n]*)?\n", re.M | re.S)


class Refused(Exception):
    pass


def run(cmd, cwd=None, check=True, shell=False):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, shell=shell)
    if check and r.returncode:
        what = cmd if shell else " ".join(cmd)
        raise RuntimeError(f"{what}: {(r.stderr or r.stdout).strip()}")
    return r


def git(*args, cwd=None, check=True):
    return run(["git", *args], cwd=cwd, check=check).stdout.strip()


def ok(*args, cwd=None):
    return run(["git", *args], cwd=cwd, check=False).returncode == 0


def rev(ref, cwd=None):
    r = run(["git", "rev-parse", "-q", "--verify", f"{ref}^{{commit}}"], cwd=cwd, check=False)
    return r.stdout.strip() if r.returncode == 0 else None


def is_ancestor(a, b, cwd=None):
    return ok("merge-base", "--is-ancestor", a, b, cwd=cwd)


def is_figure(path):
    return any(fnmatch.fnmatchcase(path, p) for p in FIGURE_FILES)


def is_table(path):
    return any(fnmatch.fnmatchcase(path, p) for p in TABLE_FILES)


def is_generated(path):
    return is_figure(path) or is_table(path)


def check_remote():
    url = git("remote", "get-url", "--push", REMOTE, check=False)
    if not url:
        raise Refused(f"no '{REMOTE}' remote here")
    if "github" in url.lower():
        raise Refused(f"'{REMOTE}' points at GitHub ({url}); stack only pushes to Forgejo")


def check_name(name, what):
    if name.startswith(("refs/", "-")) or not ok("check-ref-format", "--branch", name):
        raise Refused(f"{what} {name!r} is not a valid branch name")


def resolve_branch(name):
    """Return (ref, label) for the branch to merge."""
    if name.startswith(f"{REMOTE}/"):
        ref = f"refs/remotes/{name}"
        if not rev(ref):
            raise Refused(f"{name} does not exist (after fetch)")
        return ref, name
    check_name(name, "branch")
    remote, local = rev(f"refs/remotes/{REMOTE}/{name}"), rev(f"refs/heads/{name}")
    if remote:
        if local and local != remote and not is_ancestor(local, remote):
            raise Refused(f"local {name} has commits that are not on {REMOTE}/{name}; "
                          f"push it first, or pass {REMOTE}/{name} to stack the pushed tip")
        return f"refs/remotes/{REMOTE}/{name}", f"{REMOTE}/{name}"
    if local:
        print(f"stack: {name} is not on {REMOTE}; using the local branch")
        return f"refs/heads/{name}", name
    raise Refused(f"no branch {name} locally or on {REMOTE}")


def preview_conflicts(a, b):
    """Files `git merge a b` would leave conflicted (merge-tree, no worktree)."""
    r = run(["git", "merge-tree", "--write-tree", "--name-only", "--no-messages", a, b],
            check=False)
    if r.returncode == 0:
        return []
    if r.returncode != 1:
        raise RuntimeError(f"git merge-tree: {r.stderr.strip()}")
    return [line for line in r.stdout.splitlines()[1:] if line]


def resolve_figure_hunks(path):
    """Keep our side of each conflict hunk if both sides differ only in digits."""
    text = open(path, encoding="utf-8").read()
    bad = []

    def keep_ours(m):
        ours, theirs = m.group(1), m.group(2)
        if re.sub(r"\d+", "", ours) != re.sub(r"\d+", "", theirs):
            bad.append(1)
        return ours

    new = CONFLICT_RE.sub(keep_ours, text)
    if bad or "<<<<<<<" in new or ">>>>>>>" in new:
        return False
    with open(path, "w", encoding="utf-8") as f:
        f.write(new)
    return True


def resolve_table(wt, path):
    """Keep our side of a ticket-table README if both sides match outside the table."""
    ours = run(["git", "show", f":2:{path}"], cwd=wt).stdout
    theirs = run(["git", "show", f":3:{path}"], cwd=wt).stdout
    if not TABLE_RE.search(ours) or TABLE_RE.sub("", ours) != TABLE_RE.sub("", theirs):
        return False
    with open(os.path.join(wt, path), "w", encoding="utf-8") as f:
        f.write(ours)
    return True


def resolve_generated(wt, path):
    if is_table(path):
        return resolve_table(wt, path)
    return resolve_figure_hunks(os.path.join(wt, path))


def merge(wt, ref, label, onto):
    """Merge ref into the worktree's HEAD and commit; refuse on a real conflict."""
    msg = f"Merge {label} into {onto}"
    r = run(["git", "-c", "merge.conflictStyle=merge", "merge", "--no-ff", "--no-commit",
             ref], cwd=wt, check=False)
    if r.returncode:
        unmerged = git("diff", "--name-only", "--diff-filter=U", cwd=wt).splitlines()
        if not unmerged:
            raise Refused(f"merging {label} failed: {(r.stderr or r.stdout).strip()}")
        others = [p for p in unmerged if not is_generated(p)]
        if others:
            raise Refused(f"merging {label} conflicts in: {', '.join(unmerged)}")
        prose = [p for p in unmerged if not resolve_generated(wt, p)]
        if prose:
            raise Refused(f"merging {label} conflicts in {', '.join(prose)} beyond the "
                          "generated figures/ticket table (prose differs); resolve by hand")
        git("add", "--", *unmerged, cwd=wt)
        msg += f"\n\nGenerated-only conflicts in {', '.join(unmerged)}: kept {onto}'s side;" \
               " the refresh commit that follows regenerates them."
        print(f"stack: generated-only conflict in {', '.join(unmerged)}; kept {onto}'s side")
    git("commit", "-q", "--no-verify", "-m", msg, cwd=wt)
    print(f"stack: merged {label}")


def has_setup_recipe(wt):
    """True when the worktree's justfile defines a `setup` recipe."""
    r = subprocess.run(["just", "--summary"], cwd=wt, capture_output=True, text=True)
    return r.returncode == 0 and "setup" in r.stdout.split()


def tracked_changes(wt):
    return git("status", "--porcelain", "--untracked-files=no", cwd=wt)


def refresh_generated(wt, fix_cmd, label):
    r = run(fix_cmd, cwd=wt, check=False, shell=True)
    if not tracked_changes(wt):
        if r.returncode:
            print(f"stack: warning: fix command exited {r.returncode}:\n{r.stdout}{r.stderr}",
                  file=sys.stderr)
        return
    paths = git("diff", "--name-only", "HEAD", cwd=wt).splitlines()
    others = [p for p in paths if not is_generated(p)]
    if others:
        raise Refused(f"the fix command changed non-generated files: {', '.join(others)}")
    git("add", "-u", "--", *paths, cwd=wt)
    git("commit", "-q", "--no-verify", "-m",
        f"generated: refresh after merging {label} (check_counts.py, ticket_table.py --fix)",
        cwd=wt)
    print(f"stack: refreshed {', '.join(paths)}")


def plan(branch, onto):
    ref, label = resolve_branch(branch)
    main = f"refs/remotes/{REMOTE}/{MAIN}"
    if not rev(main):
        raise Refused(f"{REMOTE}/{MAIN} does not exist")
    onto_ref = f"refs/remotes/{REMOTE}/{onto}"
    start = onto_ref if rev(onto_ref) else main
    need_main = not is_ancestor(main, start)
    need_branch = not is_ancestor(ref, start)
    return ref, label, main, start, need_main, need_branch


def stack(args):
    check_remote()
    check_name(args.onto, "integration branch")
    if args.onto == MAIN:
        raise Refused(f"ONTO may not be {MAIN}; stack onto an integration branch "
                      f"(use --main to fast-forward {MAIN} afterwards)")
    if args.onto == args.branch.removeprefix(f"{REMOTE}/"):
        raise Refused("ONTO and BRANCH are the same branch")
    git("fetch", "-q", REMOTE)
    ref, label, main, start, need_main, need_branch = plan(args.branch, args.onto)
    start_label = start.removeprefix("refs/remotes/")
    print(f"stack: {label} onto {args.onto} (from {start_label} {rev(start)[:7]})")

    if not need_main and not need_branch:
        where = args.onto if start != main else f"{REMOTE}/{MAIN}"
        print(f"stack: {label} is already in {where}; nothing to do")
        return 0
    if args.dry_run:
        for need, what, name in ((need_main, main, f"{REMOTE}/{MAIN}"), (need_branch, ref, label)):
            if not need:
                if what == ref:
                    print(f"stack: {name} is already in {start_label}")
                continue
            files = preview_conflicts(start, what)
            if not files:
                verdict = " (clean)"
            elif all(map(is_generated, files)):
                verdict = (" (conflicts only in generated files; resolved if only the generated"
                           f" parts differ: {', '.join(files)})")
            else:
                verdict = f"; would refuse, conflicts: {', '.join(files)}"
            print(f"stack: would merge {name}{verdict}")
        print("stack: dry run; would then regenerate figures/tables, run the check, and push "
              f"{REMOTE}/{args.onto}")
        return 0

    wt = os.path.join(tempfile.mkdtemp(prefix="unify-stack-"), "wt")
    git("worktree", "add", "-q", "--detach", wt, start)
    try:
        if need_main:
            merge(wt, main, f"{REMOTE}/{MAIN}", args.onto)
        if need_branch:
            merge(wt, ref, label, args.onto)
        # A fresh worktree has no names-file link, shared cache or venv, and the
        # privacy scan fails locally without the names file (ticket 59). Link them
        # first when the merged tree has `just setup`; links are untracked/ignored.
        if args.check_cmd and has_setup_recipe(wt):
            r = subprocess.run("just setup", cwd=wt, shell=True)
            if r.returncode:
                raise Refused(f"`just setup` failed (exit {r.returncode})")
        refresh_generated(wt, args.fix_cmd, label)
        print(f"stack: running `{args.check_cmd}` in {wt}")
        r = subprocess.run(args.check_cmd, cwd=wt, shell=True)
        if r.returncode:
            raise Refused(f"`{args.check_cmd}` failed (exit {r.returncode})")
        if tracked_changes(wt):
            raise Refused(f"`{args.check_cmd}` left changes to tracked files")
        sha = git("rev-parse", "HEAD", cwd=wt)
        push = run(["git", "push", "-q", REMOTE, f"{sha}:refs/heads/{args.onto}"],
                   check=False)
        if push.returncode:
            raise Refused(f"push to {REMOTE}/{args.onto} was rejected (did it move? rerun): "
                          f"{push.stderr.strip()}")
        print(f"stack: pushed {REMOTE}/{args.onto} {sha[:7]}")
    except (Refused, RuntimeError) as e:
        raise Refused(f"{e}\n  worktree left for inspection: {wt}\n"
                      f"  remove it with: git worktree remove --force {wt}") from None
    if not args.keep:
        git("worktree", "remove", "--force", wt)
        os.rmdir(os.path.dirname(wt))

    git("fetch", "-q", REMOTE)
    if not is_ancestor(main, sha):
        raise Refused(f"{REMOTE}/{MAIN} moved during the run; {args.onto} no longer "
                      f"fast-forwards it. Rerun: just stack {args.branch} {args.onto}")
    if args.main:
        push = run(["git", "push", "-q", REMOTE, f"{sha}:refs/heads/{MAIN}"], check=False)
        if push.returncode:
            raise Refused(f"fast-forward of {REMOTE}/{MAIN} was rejected: {push.stderr.strip()}")
        git("fetch", "-q", REMOTE)
        print(f"stack: fast-forwarded {REMOTE}/{MAIN} to {sha[:7]}")
        return 0
    print(f"stack: {args.onto} fast-forwards {REMOTE}/{MAIN}. To land it:")
    print(f"  git fetch {REMOTE} && git merge --ff-only {REMOTE}/{args.onto} "
          f"&& git push {REMOTE} {MAIN}")
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("branch", help=f"branch to merge (name or {REMOTE}/name)")
    ap.add_argument("onto", nargs="?",
                    default="integration/" + datetime.now(timezone.utc).strftime("%Y-%m-%d"),
                    help="integration branch (default integration/<UTC date>)")
    ap.add_argument("--main", action="store_true",
                    help=f"also fast-forward {REMOTE}/{MAIN} to the result")
    ap.add_argument("--dry-run", action="store_true", help="report the plan; no worktree, no push")
    ap.add_argument("--keep", action="store_true", help="keep the worktree after success")
    ap.add_argument("--check-cmd", default=CHECK_CMD, help=argparse.SUPPRESS)
    ap.add_argument("--fix-cmd", default=FIX_CMD, help=argparse.SUPPRESS)
    args = ap.parse_args()
    sys.stdout.reconfigure(line_buffering=True)  # keep progress in order with the check's output
    try:
        return stack(args)
    except (Refused, RuntimeError) as e:
        print(f"stack: refused: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
