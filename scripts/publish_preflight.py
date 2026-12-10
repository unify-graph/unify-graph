#!/usr/bin/env python3
"""Go/no-go before a GitHub repository is made (or kept) public (ticket 61).

GitHub can keep unreachable objects from earlier pushes (deleted branches,
rewritten history) and serve them by commit SHA once a repository is public.
publish_verify.sh and `privacy_scan.py rev` only see history reachable from the
pushed ref, so they cannot catch this. This check asks GitHub, anonymously, for
each known-sensitive SHA in the target repository:

  404 for every SHA            -> GO
  200 for any SHA              -> NO-GO (the object is served)
  anything else (429, 5xx, network error) -> NO-GO (unknown counts as unsafe)

  python3 -I scripts/publish_preflight.py [--repo OWNER/NAME]
  just publish-preflight [OWNER/NAME]

The SHA list is private and lives outside the repository, next to the publish
rules: ${UNIFY_PUBLISH_RULES:-~/.config/unify-graph/publish}/sensitive-shas.txt
(one 40-hex SHA per line, # comments). The default repository is the one the
`origin` remote names. Output names each SHA only by its fingerprint
(fp:<10 hex> = sha256 of a fixed prefix + the SHA; not a SHA prefix, so GitHub
can't resolve it) plus its current list line as a hint. Line numbers shift when
the list is edited; fingerprints don't (ticket 66). To act on one entry:

  just publish-preflight-list            # line -> fingerprint, no network
  git rev-parse REV | python3 -I scripts/publish_preflight.py --fp-of
                                         # fingerprint of a SHA you hold
Requests carry no credentials. This tool only reports; it never changes a
repository's visibility. Safe routes: docs/agents/github-publish.md.
"""
from __future__ import annotations

import argparse
import hashlib
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

SHA_RE = re.compile(r"^[0-9a-f]{40}$")
UA = "unify-graph-publish-preflight/1.0"
FP_SALT = b"unify-graph-preflight:"


def fingerprint(sha: str) -> str:
    """Stable, non-reversible label for a SHA in output (ticket 66)."""
    return "fp:" + hashlib.sha256(FP_SALT + sha.encode()).hexdigest()[:10]


def label(line: int, sha: str) -> str:
    return f"{fingerprint(sha)} (line {line})"


def rules_dir() -> Path:
    env = os.environ.get("UNIFY_PUBLISH_RULES")
    if env:
        return Path(env)
    return Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "unify-graph" / "publish"


def load_shas(path: Path):
    """[(line number, sha)]; exits on a malformed line so a typo can't pass as GO."""
    out = []
    for i, raw in enumerate(path.read_text().splitlines(), 1):
        line = raw.split("#", 1)[0].strip()
        if not line:
            continue
        if not SHA_RE.match(line):
            sys.exit(f"publish-preflight: {path}:{i} is not a 40-hex SHA")
        out.append((i, line))
    return out


def origin_repo() -> str:
    url = subprocess.run(["git", "remote", "get-url", "origin"], capture_output=True,
                         text=True).stdout.strip()
    # https://github.com/o/r(.git), git@github.com:o/r.git, or an ssh alias such as
    # git@github-unify-graph:o/r.git
    m = re.search(r"github[\w.-]*[:/]([^/:]+/[^/]+?)(?:\.git)?$", url)
    if not m:
        sys.exit("publish-preflight: origin is not a GitHub URL; pass --repo OWNER/NAME")
    return m.group(1)


def _status(req) -> int:
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code
    except (urllib.error.URLError, TimeoutError, OSError):
        return 0


def anon_status(repo: str, sha: str = "") -> int:
    """Anonymous HTTP status of the repo page, or of one commit page."""
    url = f"https://github.com/{repo}" + (f"/commit/{sha}" if sha else "")
    return _status(urllib.request.Request(url, method="HEAD", headers={"User-Agent": UA}))


def owner_token(repo: str) -> str | None:
    """A token for the repo owner's gh account (GH_TOKEN wins); never printed."""
    if os.environ.get("GH_TOKEN"):
        return os.environ["GH_TOKEN"]
    r = subprocess.run(["gh", "auth", "token", "--user", repo.split("/")[0]],
                       capture_output=True, text=True)
    return r.stdout.strip() or None if r.returncode == 0 else None


def auth_status(repo: str, sha: str, token: str) -> int:
    """API status of one commit as the owner sees it: 200 = GitHub still serves
    the object (and would serve it anonymously once public), 404/422 = gone."""
    req = urllib.request.Request(f"https://api.github.com/repos/{repo}/commits/{sha}",
                                 headers={"User-Agent": UA, "Authorization": f"Bearer {token}",
                                          "Accept": "application/vnd.github+json"})
    s = _status(req)
    return 404 if s == 422 else s


def verdict(shas, status_of):
    """(go, served [(line, sha)], unknown [(line, sha, status)])."""
    reachable, unknown = [], []
    for line, sha in shas:
        s = status_of(sha)
        if s == 200:
            reachable.append((line, sha))
        elif s != 404:
            unknown.append((line, sha, s))
    return not reachable and not unknown, reachable, unknown


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--repo", help="OWNER/NAME on GitHub (default: the origin remote)")
    ap.add_argument("--list", action="store_true", help="print line -> fingerprint; no network")
    ap.add_argument("--fp-of", action="store_true",
                    help="read SHAs on stdin, print their fingerprints; no network")
    args = ap.parse_args(argv)
    if args.fp_of:
        for raw in sys.stdin:
            s = raw.strip()
            if s:
                print(fingerprint(s) if SHA_RE.match(s) else f"not a 40-hex SHA: line ignored")
        return 0
    path = rules_dir() / "sensitive-shas.txt"
    if not path.is_file():
        print(f"publish-preflight: NO-GO: {path} is missing; list the known-sensitive SHAs "
              "there first (docs/agents/github-publish.md)", file=sys.stderr)
        return 1
    shas = load_shas(path)
    if args.list:
        for line, sha in shas:
            print(f"line {line}: {fingerprint(sha)}")
        return 0
    if not shas:
        print(f"publish-preflight: NO-GO: {path} lists no SHA", file=sys.stderr)
        return 1
    repo = args.repo or origin_repo()
    vis = anon_status(repo)
    if vis == 200:
        mode, status_of = "anonymously (repository is public)", lambda sha: anon_status(repo, sha)
    elif vis == 404:
        # Not public (or absent): anonymous requests all 404, which proves nothing.
        # Ask as the owner: what GitHub serves the owner it serves everyone once public.
        token = owner_token(repo)
        if not token:
            print(f"publish-preflight: NO-GO: {repo} is not public and no token for its owner "
                  f"(gh auth login as {repo.split('/')[0]}, or GH_TOKEN), so nothing can be "
                  "checked", file=sys.stderr)
            return 1
        mode, status_of = "as the owner (repository is not public)", \
            lambda sha: auth_status(repo, sha, token)
    else:
        print(f"publish-preflight: NO-GO: {repo} answered HTTP {vis or 'network error'}",
              file=sys.stderr)
        return 1
    go, reachable, unknown = verdict(shas, status_of)
    print(f"publish-preflight: {repo}: {len(shas)} sensitive SHAs checked {mode}; "
          f"{len(reachable)} served, {len(unknown)} unknown, "
          f"{len(shas) - len(reachable) - len(unknown)} not found")
    if reachable:
        print(f"  served: {', '.join(label(ln, s) for ln, s in reachable)}; purge or use a "
              "fresh repository before this one is public", file=sys.stderr)
    if unknown:
        print("  unknown (HTTP status, 0 = network error): "
              + ", ".join(f"{label(ln, s)}: {st}" for ln, s, st in unknown) + "; re-run later",
              file=sys.stderr)
    print("publish-preflight: " + ("GO" if go else "NO-GO"))
    return 0 if go else 1


if __name__ == "__main__":
    sys.exit(main())
