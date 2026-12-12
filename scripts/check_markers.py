#!/usr/bin/env python3
"""No tracked text file holds a leftover git conflict marker (ticket 82).

A marker is a line that starts with exactly seven `<`, `|` or `>` characters
followed by a space or the end of the line (the opening, diff3 base and
closing markers git writes). Those lines always fail.

A line of exactly seven `=` (the separator; trailing whitespace allowed) fails
only when the same file also has one of those markers. On its own it is a
legitimate markdown setext heading underline, and a half-resolved conflict
always leaves an outer marker behind, so nothing real is missed.

Every file `git ls-files` lists is read from the working tree; symlinks,
gitlinks, files deleted in the working tree and binary files (a NUL byte in
the first 8 KB, or not UTF-8) are skipped. Reports `path:line` only, never the
line text, since some tracked files hold names that stay out of CI logs.

Tests and fixtures that need a marker build it at run time (e.g. "<" * 7), so
no exemption list is needed.
"""
from __future__ import annotations

import argparse
import re
import subprocess
import sys
from pathlib import Path

OUTER_RE = re.compile(r"^(<{7}|\|{7}|>{7})(?:[ \t]|$)")
SEP_RE = re.compile(r"^={7}[ \t]*$")


def tracked(root: Path):
    out = subprocess.run(["git", "-C", str(root), "ls-files", "-z"],
                         check=True, capture_output=True).stdout
    return [p for p in out.decode().split("\0") if p]


def file_problems(text: str):
    outer, sep = [], []
    for n, line in enumerate(text.splitlines(), 1):
        line = line.rstrip("\r")
        if OUTER_RE.match(line):
            outer.append(n)
        elif SEP_RE.match(line):
            sep.append(n)
    return sorted(outer + sep) if outer else []


def problems(root: Path):
    for rel in tracked(root):
        path = root / rel
        if path.is_symlink() or not path.is_file():
            continue
        data = path.read_bytes()
        if b"\0" in data[:8192]:
            continue
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError:
            continue
        for n in file_problems(text):
            yield f"{rel}:{n}"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--root", type=Path, default=Path(__file__).resolve().parent.parent)
    found = list(problems(ap.parse_args(argv).root))
    for p in found:
        print(f"check-markers: {p}: conflict marker", file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
