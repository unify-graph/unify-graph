#!/usr/bin/env python3
"""Claim a ticket on Forgejo before working on it (tickets 38, 46, 53).

Two sessions picked up the same ticket twice on 2026-12-09 (17/24, then 35),
because a ticket's `Status:` only changed when the work was done. A claim is a
small commit on the remote's `claims` branch, so every session sees it on its
next fetch, whatever branch or worktree it works in. Claims used to be commits
on main; every claim then broke the fast-forward of waiting work branches
(ticket 53), so main now only moves when work lands.

  claim_ticket.py claim NN [--by NAME]     claim a ready-for-agent/-human ticket
  claim_ticket.py release NN [--by NAME]   drop your claim
  claim_ticket.py status                   list claimed tickets
  claim_ticket.py new SLUG [--title T] [--feature F]
                                           reserve the next number on the claims
                                           branch and write a needs-triage stub
                                           NN-SLUG.md into the working tree
  claim_ticket.py migrate [--apply] [--strip-local]
                                           copy the old `Claimed-by:` lines on
                                           main to the claims branch (dry run
                                           unless --apply)

NN is the ticket number (`07`) or a path. Tickets are read from the remote's
main, never the local checkout. The claims branch is written with plumbing (a
temporary index, commit-tree) on top of its fetched tip and pushed as a
fast-forward, retried if another push lands first; the working tree and index
are not touched (except that `new` writes the stub file). Claiming your own
claim again is refused unless --resume (ticket 74): two sessions sharing a
name, or the default user@host, would otherwise both "hold" one ticket.
Give every session a distinct CLAIM_AS.

The claims branch is an orphan history with one file per record:
  <feature>/claims/NN     Ticket: <path on main>
                          Claimed-by: NAME (2026-12-10; was ready-for-agent)
                          (or `Released-by: NAME (date)` -- see legacy below)
  <feature>/reserved/NN   Slug: / Title: / Reserved-by: NAME (date)

A ticket's `Status:` on main is never changed by claiming; its work branch
sets the final status (`done`) when it lands. `status` skips claims whose
ticket is done/resolved/wontfix on main, so a landed ticket drops out of the
list as it did before.

Legacy claims: before ticket 53, a claim set `Status: claimed` plus a
`Claimed-by:` line on main. Those still count as claims while the claims branch
holds no record for the ticket, so nothing is lost before or during migration;
once a record exists it wins. Releasing a legacy claim writes a `Released-by:`
record, since main still carries the old line.

Freshness (ticket 60): every command first compares this file with the copy on
the remote's main and refuses when they differ, since a stale copy reads and
writes claims where other sessions no longer look (on 2026-12-10 a pre-53 copy
double-claimed two tickets). Update the checkout (`git merge forgejo/main`) or
run from one that is current. CLAIM_ALLOW_STALE=1 skips the check, for work on
this script itself. A remote main without the file (other repos, tests) skips it.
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
TERMINAL = {"done", "resolved", "wontfix"}
STATUS_RE = re.compile(r"^Status:[ \t]*(\S+)[ \t]*$", re.M)
CLAIM_RE = re.compile(r"^Claimed-by:[ \t]*(.+?)[ \t]+\((\d{4}-\d{2}-\d{2}); was ([\w-]+)\)[ \t]*\n", re.M)
RELEASED_RE = re.compile(r"^Released-by:[ \t]*(.+?)[ \t]+\((\d{4}-\d{2}-\d{2})\)[ \t]*$", re.M)
TICKET_PATH_RE = re.compile(r"^docs/tasks/([^/]+)/issues/(\d+)-[^/]+\.md$")
RETRIES = 5


class Refused(Exception):
    pass


def git(*args, env=None, inp=None):
    r = subprocess.run(["git", *args], capture_output=True, text=True, input=inp,
                       env={**os.environ, **(env or {})})
    if r.returncode:
        raise RuntimeError(f"git {' '.join(args)}: {r.stderr.strip()}")
    return r.stdout


def fetch(remote, branch, missing_ok=False):
    """Fetch remote/branch and return its tip; None if missing_ok and it doesn't exist."""
    if missing_ok and not git("ls-remote", remote, f"refs/heads/{branch}").strip():
        return None
    git("fetch", "-q", remote, f"+refs/heads/{branch}:refs/remotes/{remote}/{branch}")
    return git("rev-parse", f"refs/remotes/{remote}/{branch}").strip()


def check_fresh(args):
    """Refuse to run when this file differs from the remote main's copy (ticket 60)."""
    if os.environ.get("CLAIM_ALLOW_STALE"):
        return
    tip = fetch(args.remote, args.branch)
    rel = Path(__file__).resolve().relative_to(Path(__file__).resolve().parent.parent).as_posix()
    try:
        remote = git("show", f"{tip}:{rel}")
    except RuntimeError:
        return
    if remote != Path(__file__).read_text():
        raise Refused(f"this checkout's {rel} differs from {args.remote}/{args.branch}'s; it may "
                      f"read and write claims where other sessions don't look. Update this "
                      f"checkout (git merge {args.remote}/{args.branch}) or run from a current one "
                      f"(CLAIM_ALLOW_STALE=1 only when changing this script)")


def tips(args):
    return fetch(args.remote, args.branch), fetch(args.remote, args.claims_branch, missing_ok=True)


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


def released_text(text, previous):
    """The ticket text with a legacy claim undone (migrate --strip-local)."""
    text = CLAIM_RE.sub("", text, count=1)
    return STATUS_RE.sub(f"Status: {previous}", text, count=1)


def record_key(path):
    m = TICKET_PATH_RE.match(path)
    if not m:
        raise Refused(f"{path} is not docs/tasks/<feature>/issues/NN-<slug>.md")
    return f"{m.group(1)}/claims/{m.group(2)}"


def ref_files(tip, prefix):
    """{path: text} for the files under prefix on the claims branch."""
    if tip is None:
        return {}
    return {p: git("show", f"{tip}:{p}")
            for p in git("ls-tree", "-r", "--name-only", tip, "--", prefix or ".").splitlines()}


def ref_text(tip, path):
    if tip is None or not git("ls-tree", tip, "--", path).strip():
        return None
    return git("show", f"{tip}:{path}")


class State:
    """One ticket's claim state: main's text plus the claims-branch record."""

    def __init__(self, path, text, record):
        self.path = path
        self.num = TICKET_PATH_RE.match(path).group(2)
        self.status, self.legacy = parse(text)
        self.record = record
        # The status main would have without a legacy claim line.
        self.base = self.legacy[2] if self.status == "claimed" and self.legacy else self.status
        if record is not None:
            c = CLAIM_RE.search(record)
            self.claim = (c.group(1), c.group(2), c.group(3)) if c else None
        else:
            self.claim = self.legacy if self.status == "claimed" else None

    @property
    def unknown_claim(self):
        """Old-style `Status: claimed` with no Claimed-by line and no record."""
        return self.record is None and self.status == "claimed" and not self.legacy


def state(main_tip, claims_tip, path):
    key = record_key(path)
    return State(path, git("show", f"{main_tip}:{path}"), ref_text(claims_tip, key))


def commit_ref(tip, changes, message):
    """Commit {path: text, or None to delete} on top of tip (None: a root commit)."""
    with tempfile.TemporaryDirectory() as d:
        env = {"GIT_INDEX_FILE": os.path.join(d, "index")}
        git("read-tree", *([tip] if tip else ["--empty"]), env=env)
        for path, text in changes.items():
            if text is None:
                git("update-index", "--force-remove", "--", path, env=env)
            else:
                blob = git("hash-object", "-w", "--stdin", inp=text).strip()
                git("update-index", "--add", "--cacheinfo", f"100644,{blob},{path}", env=env)
        tree = git("write-tree", env=env).strip()
    return git("commit-tree", tree, *(["-p", tip] if tip else []), "-m", message).strip()


def push(remote, branch, sha):
    r = subprocess.run(["git", "push", "-q", remote, f"{sha}:refs/heads/{branch}"],
                       capture_output=True, text=True)
    return r.returncode == 0


def today():
    return datetime.now(timezone.utc).strftime("%Y-%m-%d")


def act(args):
    for _ in range(RETRIES):
        main_tip, claims_tip = tips(args)
        path = find_ticket(main_tip, args.ticket)
        s = state(main_tip, claims_tip, path)
        num, key = s.num, record_key(path)
        if args.cmd == "claim":
            if s.base not in CLAIMABLE and s.base != "claimed":
                raise Refused(f"ticket {num} is {s.base}; only {', '.join(sorted(CLAIMABLE))} can be claimed")
            if s.claim:
                if s.claim[0] == args.by:
                    # Ticket 74: two sessions sharing a name (or the default
                    # user@host) both passed here as "you". Only an explicit
                    # resume of your own earlier claim is a no-op.
                    if args.resume:
                        print(f"ticket {num} already claimed by you ({s.claim[1]}); resuming")
                        return 0
                    raise Refused(f"ticket {num} is already claimed under the name {args.by} since "
                                  f"{s.claim[1]}. If another session uses that name, it holds the "
                                  f"ticket: stop, or pick a distinct CLAIM_AS. If you are that "
                                  f"session resuming its own work, pass --resume.")
                raise Refused(f"ticket {num} is claimed by {s.claim[0]} since {s.claim[1]}")
            if s.unknown_claim:
                raise Refused(f"ticket {num} is claimed by someone (no Claimed-by line)")
            change = f"Ticket: {path}\nClaimed-by: {args.by} ({today()}; was {s.base})\n"
            msg = f"tasks: claim {num} ({args.by})"
        else:
            if not s.claim:
                raise Refused(f"ticket {num} is {s.base}, not claimed")
            if s.claim[0] != args.by:
                raise Refused(f"ticket {num} is claimed by {s.claim[0]}, not {args.by}")
            # Main still carries a legacy claim line: record the release, or it would count again.
            change = (f"Ticket: {path}\nReleased-by: {args.by} ({today()})\n"
                      if s.status == "claimed" and s.legacy else None)
            msg = f"tasks: release {num} ({args.by})"
        sha = commit_ref(claims_tip, {key: change}, msg)
        if push(args.remote, args.claims_branch, sha):
            print(f"{msg} -> {args.remote}/{args.claims_branch} {sha[:7]}")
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


def write_stub(path, text):
    """Write the stub into the working tree and refresh its feature's table. Returns a note."""
    r = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True)
    if r.returncode:
        return "not in a git checkout; create it from the stub above"
    root = Path(r.stdout.strip())
    f = root / path
    if f.exists():
        return "a file already exists there in your working tree; left it alone"
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(text)
    readme = f.parent.parent / "README.md"
    if readme.is_file():
        tickets = {p.name: p.read_text() for p in f.parent.glob("*.md")
                   if ticket_table.NAME_RE.match(p.name)}
        old = readme.read_text()
        new = ticket_table.update_readme(old, tickets)
        if new is not None and new != old:
            readme.write_text(new)
    return "stub written to your working tree; fill it in, triage it, and land it on a branch"


def new(args):
    """Reserve the next ticket number on the claims branch; the stub lands with a work branch."""
    slug = args.ticket
    if not SLUG_RE.match(slug):
        raise Refused(f"slug must be lowercase words joined by hyphens: {slug!r}")
    for _ in range(RETRIES):
        main_tip, claims_tip = tips(args)
        feat = feature_dir(main_tip, args.feature)
        name = feat.rsplit("/", 1)[1]
        nums = [int(m.group(1)) for p in
                git("ls-tree", "--name-only", main_tip, "--", f"{feat}/issues/").splitlines()
                if (m := re.search(r"/(\d+)-[^/]+\.md$", p))]
        nums += [int(p.rsplit("/", 1)[1]) for p in ref_files(claims_tip, f"{name}/reserved/")
                 if p.rsplit("/", 1)[1].isdigit()]
        num = f"{max(nums, default=0) + 1:02d}"
        path = f"{feat}/issues/{num}-{slug}.md"
        title = args.title or slug
        msg = f"tasks: file {num} ({slug})"
        record = f"Slug: {slug}\nTitle: {title}\nReserved-by: {args.by} ({today()})\n"
        sha = commit_ref(claims_tip, {f"{name}/reserved/{num}": record}, msg)
        if push(args.remote, args.claims_branch, sha):
            print(f"{msg} -> {args.remote}/{args.claims_branch} {sha[:7]}")
            if args.no_stub:
                print(f"{path}: reserved; no stub written (--no-stub)")
            else:
                print(f"{path}: {write_stub(path, stub(num, title))}")
            return 0
    raise Refused(f"could not push after {RETRIES} attempts; the remote kept moving")


def ticket_paths(tip):
    return [p for p in git("ls-tree", "-r", "--name-only", tip, "--", "docs/tasks").splitlines()
            if TICKET_PATH_RE.match(p)]


def status(args):
    main_tip, claims_tip = tips(args)
    records = ref_files(claims_tip, "")
    for path in ticket_paths(main_tip):
        text = git("show", f"{main_tip}:{path}")
        if not STATUS_RE.search(text):
            continue
        s = State(path, text, records.get(record_key(path)))
        if s.base in TERMINAL:
            continue
        if s.claim:
            print(f"{path}: {s.claim[0]} since {s.claim[1]}")
        elif s.unknown_claim:
            print(f"{path}: unknown")
    return 0


def migrate(args):
    """Copy legacy `Claimed-by:` lines on main to the claims branch. Dry run unless --apply.

    A record already on the claims branch always wins (it is newer than the
    legacy line), so a re-run copies nothing and nothing is ever overwritten.
    """
    for _ in range(RETRIES):
        main_tip, claims_tip = tips(args)
        records = ref_files(claims_tip, "")
        changes, notes = {}, []
        for path in ticket_paths(main_tip):
            text = git("show", f"{main_tip}:{path}")
            if not STATUS_RE.search(text):
                continue
            st, legacy = parse(text)
            if st != "claimed":
                continue
            if not legacy:
                notes.append(f"{path}: Status: claimed without a Claimed-by line; nothing to copy")
                continue
            key = record_key(path)
            rec = records.get(key)
            c = CLAIM_RE.search(rec) if rec else None
            if rec is None:
                changes[key] = f"Ticket: {path}\nClaimed-by: {legacy[0]} ({legacy[1]}; was {legacy[2]})\n"
                notes.append(f"{path}: {'copy' if args.apply else 'would copy'} "
                             f"{legacy[0]} since {legacy[1]}")
            elif c and c.group(1) == legacy[0]:
                notes.append(f"{path}: already on {args.claims_branch}")
            elif c:
                notes.append(f"{path}: main says {legacy[0]}, {args.claims_branch} says "
                             f"{c.group(1)}; kept {args.claims_branch}")
            else:
                notes.append(f"{path}: released on {args.claims_branch}; not copied")
        if not changes or not args.apply:
            print("\n".join(notes + [f"migrate: {len(changes)} claim(s) to copy"
                                      + ("; rerun with --apply to push them" if changes else "")]))
            if args.strip_local:
                strip_local(main_tip, records)
            return 0
        msg = f"tasks: migrate {len(changes)} claim(s) from {args.branch}"
        sha = commit_ref(claims_tip, changes, msg)
        if push(args.remote, args.claims_branch, sha):
            print("\n".join(notes + [f"{msg} -> {args.remote}/{args.claims_branch} {sha[:7]}"]))
            tip = fetch(args.remote, args.claims_branch)
            missing = [k for k, v in changes.items() if ref_text(tip, k) != v]
            if missing:
                raise Refused(f"after push, records missing on {args.claims_branch}: {', '.join(missing)}")
            if args.strip_local:
                strip_local(main_tip, ref_files(tip, ""))
            return 0
    raise Refused(f"could not push after {RETRIES} attempts; the remote kept moving")


def strip_local(main_tip, records):
    """Undo legacy claim lines in the working tree for tickets the claims branch already covers.

    Only touches files whose record is on the pushed claims branch, so a claim is
    never dropped before it is copied; commit the result on a branch with
    `just ticket-table --fix`.
    """
    root = Path(git("rev-parse", "--show-toplevel").strip())
    for path in ticket_paths(main_tip):
        key = record_key(path)
        if key not in records:
            continue
        f = root / path
        if not f.is_file():
            continue
        text = f.read_text()
        st, legacy = parse(text)
        if st == "claimed" and legacy:
            f.write_text(released_text(text, legacy[2]))
            print(f"{path}: legacy claim line removed from the working tree")


def parse_args(argv=None):
    default_by = os.environ.get("CLAIM_AS") or f"{getpass.getuser()}@{socket.gethostname()}"
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("cmd", choices=["claim", "release", "status", "new", "migrate"])
    ap.add_argument("ticket", nargs="?", help="ticket number or path; for new, the slug")
    ap.add_argument("--title", help="new: the ticket title (default: the slug)")
    ap.add_argument("--feature", help="new: feature directory under docs/tasks/ (default: the only one)")
    ap.add_argument("--by", default=default_by, help="claimant label (default $CLAIM_AS or user@host)")
    ap.add_argument("--remote", default="forgejo")
    ap.add_argument("--branch", default="main", help="branch the tickets are read from")
    ap.add_argument("--claims-branch", default="claims", help="branch claims and reservations live on")
    ap.add_argument("--apply", action="store_true", help="migrate: push (default: dry run)")
    ap.add_argument("--resume", action="store_true",
                    help="claim: accept a claim already held under your name (your own earlier claim)")
    ap.add_argument("--no-stub", action="store_true",
                    help="new: reserve only; `just start NN` writes the stub into its worktree")
    ap.add_argument("--strip-local", action="store_true",
                    help="migrate: also undo the copied legacy claim lines in the working tree")
    args = ap.parse_args(argv)
    if args.cmd in ("claim", "release", "new") and not args.ticket:
        ap.error("claim/release need a ticket number or path; new needs a slug")
    return args


def main(argv=None):
    args = parse_args(argv)
    try:
        check_fresh(args)
        if args.cmd == "status":
            return status(args)
        if args.cmd == "migrate":
            return migrate(args)
        if args.cmd == "new":
            return new(args)
        return act(args)
    except Refused as e:
        print(f"claim_ticket: {e}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
