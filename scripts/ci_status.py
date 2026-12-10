#!/usr/bin/env python3
"""Forgejo Actions status from the command line (ticket 43).

  ci_status.py [BRANCH] [--limit N] [--sha SHA]

Lists the latest workflow runs (status, branch, commit, title) for the repo
behind the `forgejo` remote, newest first, filtered to BRANCH when given.
With --sha, exits 0 if the run for that commit succeeded, 1 if it failed or
was cancelled, 2 if it is still queued or running, 3 if there is no run.

Auth: the token of the `tea` login whose URL matches the forgejo remote
(~/.config/tea/config.yml). The token is never printed. This Forgejo does
not serve job logs through the API, so each failed run links to its page.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import re
import subprocess
import sys
import urllib.error
import urllib.request

TEA_CONFIG = pathlib.Path.home() / ".config" / "tea" / "config.yml"


def remote():
    url = subprocess.run(["git", "remote", "get-url", "forgejo"], capture_output=True,
                         text=True, check=True).stdout.strip()
    m = re.match(r"^(https?://[^/]+)/(?:[^@/]+@)?([^/]+)/([^/]+?)(?:\.git)?$", re.sub(r"//[^@/]*@", "//", url))
    if not m:
        sys.exit(f"ci_status: cannot parse the forgejo remote URL")
    return m.group(1), m.group(2), m.group(3)


def token_for(base):
    if not TEA_CONFIG.exists():
        sys.exit("ci_status: no tea config; run `tea login add` first")
    text = TEA_CONFIG.read_text()
    for block in re.split(r"\n\s*-\s+name:", text):
        if base in block:
            m = re.search(r"\btoken:\s*(\S+)", block)
            if m:
                return m.group(1)
    sys.exit(f"ci_status: no tea login with a token for {base}")


def runs(base, owner, repo, tok, limit):
    req = urllib.request.Request(f"{base}/api/v1/repos/{owner}/{repo}/actions/tasks?limit={limit}",
                                 headers={"Authorization": f"token {tok}", "Accept": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            return json.loads(r.read()).get("workflow_runs", [])
    except urllib.error.HTTPError as e:
        sys.exit(f"ci_status: API returned {e.code}")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("branch", nargs="?")
    ap.add_argument("--limit", type=int, default=15)
    ap.add_argument("--sha")
    args = ap.parse_args()
    base, owner, repo = remote()
    rs = runs(base, owner, repo, token_for(base), max(args.limit, 50) if args.sha else args.limit)
    if args.sha:
        hit = [r for r in rs if r.get("head_sha", "").startswith(args.sha)]
        if not hit:
            print(f"no run for {args.sha}")
            return 3
        r = hit[0]
        print(f"#{r['run_number']} {r['status']} {r['head_branch']} {r['head_sha'][:7]} {r.get('url', '')}")
        return {"success": 0, "failure": 1, "cancelled": 1}.get(r["status"], 2)
    for r in rs:
        if args.branch and r.get("head_branch") != args.branch:
            continue
        line = f"#{r['run_number']:<4} {r['status']:<9} {r.get('head_branch', ''):<32} {r.get('head_sha', '')[:7]}  {r.get('display_title', '')[:60]}"
        if r["status"] == "failure":
            line += f"\n       {r.get('url', '')}"
        print(line)
    return 0


if __name__ == "__main__":
    sys.exit(main())
