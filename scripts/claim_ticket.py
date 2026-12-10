#!/usr/bin/env python3
"""Claim a ticket on Forgejo before working on it (ticket 38).

Two sessions picked up the same ticket twice on 2026-12-09 (17/24, then 35),
because a ticket's `Status:` only changed when the work was done. A claim is a
one-file commit pushed straight to the remote's main, so every session sees it
on its next fetch, whatever branch or worktree it works in.

  claim_ticket.py claim NN [--by NAME]     ready-for-agent/-human -> claimed
  claim_ticket.py release NN [--by NAME]   claimed -> the status it had before
  claim_ticket.py status                   list claimed tickets on the remote
  claim_ticket.py new SLUG [--title T] [--feature F]
                                           reserve the next number: commit a
                                           needs-triage stub NN-SLUG.md (ticket 46)

NN is the ticket number (`07`) or a path. The remote is read, never the local
checkout, and the working tree and index are not touched: the commit is built
with plumbing on top of the fetched tip and pushed as a fast-forward, retried
if another push lands first. Claiming your own claim again is a no-op.

If the feature README has a generated ticket table (ticket 44), the same
commit refreshes it, so `just check` on the remote's main stays green.

The claim line keeps the previous status so release can restore it:
  Status: claimed
  Claimed-by: NAME (2026-12-09; was ready-for-agent)
"""
from __future__ import annotations

import argparse
import getpass
import os
import re
import socket
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import ticket_table  # noqa: E402

CLAIMABLE = {"ready-for-agent", "ready-for-human"}
STATUS_RE = re.compile(r"^Status:[ \t]*(\S+)[ \t]*$", re.M)
CLAIM_RE = re.compile(r"^Claimed-by:[ \t]*(.+?)[ \t]+\((\d{4}-\d{2}-\d{2}); was ([\w-]+)\)[ \t]*\n", re.M)
RETRIES = 5


class Refused(Exception):
    pass


def git(*args, env=None, inp=None):
    r = subprocess.run(["git", *args], capture_output=True, text=True, input=inp,
                       env={**os.environ, **(env or {})})
    if r.returncode:
        raise RuntimeError(f"git {' '.join(args)}: {r.stderr.strip()}")
    return r.stdout


def fetch(remote, branch):
    git("fetch", "-q", remote, f"+refs/heads/{branch}:refs/remotes/{remote}/{branch}")
    return git("rev-parse", f"refs/remotes/{remote}/{branch}").strip()


def find_ticket(tip, ref):
    if "/" in ref:
        return ref
    num = ref.zfill(2)
    paths = [p for p in git("ls-tree", "-r", "--name-only", tip, "--", "docs/tasks").splitlines()
             if re.search(rf"/issues/{re.escape(num)}-[^/]+\.md$", p)]
    if not paths:
        raise Refused(f"no ticket {num} under docs/tasks/*/issues/ on the remote")
    if len(paths) > 1:
        raise Refused(f"ticket {num} is ambiguous; pass the path: {', '.join(paths)}")
    return paths[0]


def parse(text):
    m = STATUS_RE.search(text)
    if not m:
        raise Refused("ticket has no Status: line")
    c = CLAIM_RE.search(text)
    return m.group(1), (c.group(1), c.group(2), c.group(3)) if c else None


def claimed_text(text, by, today):
    status, _ = parse(text)
    m = STATUS_RE.search(text)
    return (text[:m.start()] + f"Status: claimed\nClaimed-by: {by} ({today}; was {status})"
            + text[m.end():])


def released_text(text, previous):
    text = CLAIM_RE.sub("", text, count=1)
    return STATUS_RE.sub(f"Status: {previous}", text, count=1)


def with_table(tip, path, text):
    """{path: text}, plus the feature README with its table refreshed if it has one."""
    files = {path: text}
    feature = path.rsplit("/issues/", 1)[0]
    readme_path = f"{feature}/README.md"
    if not git("ls-tree", tip, "--", readme_path).strip():
        return files
    tickets = {}
    for p in git("ls-tree", "--name-only", tip, "--", f"{feature}/issues/").splitlines():
        name = p.rsplit("/", 1)[1]
        if ticket_table.NAME_RE.match(name):
            tickets[name] = git("show", f"{tip}:{p}")
    tickets[path.rsplit("/", 1)[1]] = text  # the changed ticket, or a new one
    readme = git("show", f"{tip}:{readme_path}")
    new = ticket_table.update_readme(readme, tickets)
    if new is not None and new != readme:
        files[readme_path] = new
    return files


def commit_files(tip, files, message):
    with tempfile.TemporaryDirectory() as d:
        env = {"GIT_INDEX_FILE": os.path.join(d, "index")}
        git("read-tree", tip, env=env)
        for path, text in files.items():
            entry = git("ls-tree", tip, "--", path).split()
            mode = entry[0] if entry else "100644"
            blob = git("hash-object", "-w", "--stdin", inp=text).strip()
            git("update-index", "--add", "--cacheinfo", f"{mode},{blob},{path}", env=env)
        tree = git("write-tree", env=env).strip()
    return git("commit-tree", tree, "-p", tip, "-m", message).strip()


def push(remote, branch, sha):
    r = subprocess.run(["git", "push", "-q", remote, f"{sha}:refs/heads/{branch}"],
                       capture_output=True, text=True)
    return r.returncode == 0


def act(args):
    today = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    for _ in range(RETRIES):
        tip = fetch(args.remote, args.branch)
        path = find_ticket(tip, args.ticket)
        text = git("show", f"{tip}:{path}")
        status, claim = parse(text)
        num = re.search(r"/(\d+)-[^/]+$", path).group(1)
        if args.cmd == "claim":
            if status == "claimed":
                if claim and claim[0] == args.by:
                    print(f"ticket {num} already claimed by you ({claim[1]})")
                    return 0
                who = f"{claim[0]} since {claim[1]}" if claim else "someone (no Claimed-by line)"
                raise Refused(f"ticket {num} is claimed by {who}")
            if status not in CLAIMABLE:
                raise Refused(f"ticket {num} is {status}; only {', '.join(sorted(CLAIMABLE))} can be claimed")
            new, msg = claimed_text(text, args.by, today), f"tasks: claim {num} ({args.by})"
        else:
            if status != "claimed" or not claim:
                raise Refused(f"ticket {num} is {status}, not claimed")
            if claim[0] != args.by:
                raise Refused(f"ticket {num} is claimed by {claim[0]}, not {args.by}")
            new, msg = released_text(text, claim[2]), f"tasks: release {num} ({args.by})"
        sha = commit_files(tip, with_table(tip, path, new), msg)
        if push(args.remote, args.branch, sha):
            print(f"{msg} -> {args.remote}/{args.branch} {sha[:7]}")
            return 0
    raise Refused(f"could not push after {RETRIES} attempts; the remote kept moving")


SLUG_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")


def stub(num, title):
    return (f"# {num} — {title}\n\nType: task\nStatus: needs-triage\nBlocked by: —\n\n"
            "Spec: [spec.md](../spec.md)\n\n## What\n\nTODO\n\n## Done when\n\n- TODO\n")


def feature_dir(tip, wanted):
    feats = sorted({p.split("/issues/")[0] for p in
                    git("ls-tree", "-r", "--name-only", tip, "--", "docs/tasks").splitlines()
                    if "/issues/" in p})
    if wanted:
        path = wanted if wanted.startswith("docs/tasks/") else f"docs/tasks/{wanted}"
        if path not in feats:
            raise Refused(f"no feature {wanted}; have: {', '.join(feats)}")
        return path
    if len(feats) != 1:
        raise Refused(f"pass --feature, one of: {', '.join(feats)}")
    return feats[0]


def new(args):
    """Reserve the next ticket number by committing a stub straight to the remote."""
    slug = args.ticket
    if not SLUG_RE.match(slug):
        raise Refused(f"slug must be lowercase words joined by hyphens: {slug!r}")
    for _ in range(RETRIES):
        tip = fetch(args.remote, args.branch)
        feat = feature_dir(tip, args.feature)
        nums = [int(m.group(1)) for p in
                git("ls-tree", "--name-only", tip, "--", f"{feat}/issues/").splitlines()
                if (m := re.search(r"/(\d+)-[^/]+\.md$", p))]
        num = f"{max(nums, default=0) + 1:02d}"
        path = f"{feat}/issues/{num}-{slug}.md"
        msg = f"tasks: file {num} ({slug})"
        sha = commit_files(tip, with_table(tip, path, stub(num, args.title or slug)), msg)
        if push(args.remote, args.branch, sha):
            print(f"{msg} -> {args.remote}/{args.branch} {sha[:7]}")
            print(f"{path}: pull {args.remote}/{args.branch}, then fill it in and triage it")
            return 0
    raise Refused(f"could not push after {RETRIES} attempts; the remote kept moving")


def status(args):
    tip = fetch(args.remote, args.branch)
    for path in git("ls-tree", "-r", "--name-only", tip, "--", "docs/tasks").splitlines():
        if not re.search(r"/issues/\d+-[^/]+\.md$", path):
            continue
        text = git("show", f"{tip}:{path}")
        if not STATUS_RE.search(text):
            continue
        st, claim = parse(text)
        if st == "claimed":
            who = f"{claim[0]} since {claim[1]}" if claim else "unknown"
            print(f"{path}: {who}")
    return 0


def main():
    default_by = os.environ.get("CLAIM_AS") or f"{getpass.getuser()}@{socket.gethostname()}"
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("cmd", choices=["claim", "release", "status", "new"])
    ap.add_argument("ticket", nargs="?", help="ticket number or path; for new, the slug")
    ap.add_argument("--title", help="new: the ticket title (default: the slug)")
    ap.add_argument("--feature", help="new: feature directory under docs/tasks/ (default: the only one)")
    ap.add_argument("--by", default=default_by, help="claimant label (default $CLAIM_AS or user@host)")
    ap.add_argument("--remote", default="forgejo")
    ap.add_argument("--branch", default="main")
    args = ap.parse_args()
    try:
        if args.cmd == "status":
            return status(args)
        if not args.ticket:
            ap.error("claim/release need a ticket number or path; new needs a slug")
        if args.cmd == "new":
            return new(args)
        return act(args)
    except Refused as e:
        print(f"claim_ticket: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
