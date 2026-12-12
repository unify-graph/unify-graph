#!/usr/bin/env python3
"""PreToolUse guard (ticket 96): keep the names files and the large data files out of context.

AGENTS.md "Context and privacy" rules, enforced:
- .kb/candidates.cue and .kb/candidates.local.cue hold candidate names, some withheld.
  Look one up with `just candidate <key or hash prefix>`; never read or grep the files.
- The raw and generated JSON files (discovery*.json, graph.json, report.json,
  insights.json, analysis_export.json, scripts/*_results.json) are large. Inspect
  structure with `head -c 500`, or query the CUE with `cue export -e`.

Reads stdin as Claude Code's hook JSON. Exit 2 blocks the call and shows stderr to Claude;
exit 0 lets it through. Never fails closed on a malformed payload.
"""
import fnmatch
import json
import re
import sys

CANDIDATES = re.compile(r"(^|[/\s'\"=])(\.kb/)?candidates(\.local)?\.cue\b")
LARGE_JSON = re.compile(
    r"(^|[/\s'\"=])(discovery2?|graph|report|insights|analysis_export)\.json\b"
    r"|scripts/[\w.-]*_results\.json\b"
)
# Shell commands that dump or search file contents.
DUMPERS = re.compile(r"\b(cat|less|more|tail|grep|rg|ag|jq|yq|sed|awk|python3?|node|bat|view|strings|xxd|od)\b")
HEAD_BYTES = re.compile(r"\bhead\s+(-c\s*\d+|--bytes[= ]\d+)")

CAND_MSG = ("Blocked: .kb/candidates*.cue holds candidate names, some withheld. "
            "Use `just candidate <key or hash prefix>` instead (AGENTS.md, context and privacy).")
JSON_MSG = ("Blocked: that JSON file is large. Inspect structure with `head -c 500 <file>`, "
            "or query the CUE with `mise exec -- cue export -e <expr> ./...` (AGENTS.md, context and privacy).")


def check_path(p: str):
    if not p:
        return None
    if CANDIDATES.search(p):
        return CAND_MSG
    if LARGE_JSON.search(p):
        return JSON_MSG
    return None


GUARDED_NAMES = [".kb/candidates.cue", ".kb/candidates.local.cue", "candidates.cue", "candidates.local.cue",
                 "discovery.json", "discovery2.json", "graph.json", "report.json", "insights.json",
                 "analysis_export.json", "scripts/x_results.json"]


def check_grep(path: str, glob: str):
    msg = check_path(path)
    if msg:
        return msg
    for name in GUARDED_NAMES:
        if glob and (fnmatch.fnmatch(name, glob) or fnmatch.fnmatch(name.rsplit("/", 1)[-1], glob)):
            return check_path(name)
    # A grep over the .kb directory with no narrowing glob reads the candidates files too.
    if not glob and path.rstrip("/").endswith(".kb"):
        return CAND_MSG + " (pass a glob that leaves them out, e.g. glob: \"sources.cue\")"
    return None


def check_bash(cmd: str):
    if CANDIDATES.search(cmd):
        # `just candidate` is the sanctioned lookup; vet runs read the package, not the text.
        if re.match(r"\s*just\s+candidate\b", cmd) or not DUMPERS.search(cmd):
            return None
        return CAND_MSG
    if LARGE_JSON.search(cmd):
        stripped = HEAD_BYTES.sub("", cmd)
        if DUMPERS.search(stripped) or re.search(r"\bhead\b", stripped):
            return JSON_MSG
    return None


def main() -> int:
    try:
        payload = json.load(sys.stdin)
    except ValueError:
        return 0
    tool = payload.get("tool_name", "")
    args = payload.get("tool_input") or {}
    if tool == "Read":
        msg = check_path(args.get("file_path", ""))
    elif tool == "Grep":
        msg = check_grep(args.get("path", "") or "", args.get("glob", "") or "")
    elif tool == "Bash":
        msg = check_bash(args.get("command", ""))
    else:
        msg = None
    if msg:
        print(msg, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
