#!/usr/bin/env python3
"""The site's HTML pages parse: elements that need a closing tag are closed and
nested, and inline scripts are valid (ticket 82).

Each page (default `site/*.html`) goes through Python's `html.parser`. Only the
elements in STRICT are tracked: their end tags are required, so an unclosed one,
a close that does not match the innermost open one, or a stray close fails.
Elements with optional end tags (p, li, td, tr, ...) and void elements are not
tracked, so valid HTML that omits them passes.

An inline `<script>` (no src) of type JavaScript or module goes through
`node --check` when node runs; without node the check is skipped with a note.
An inline `application/ld+json` script must parse as JSON. Reports
`path:line: problem`.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import tempfile
from functools import lru_cache
from html.parser import HTMLParser
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

STRICT = {"div", "script", "style", "section", "main", "nav", "header", "footer",
          "aside", "article", "form", "button", "select", "textarea", "ul", "ol",
          "template", "svg"}
JS_TYPES = {"", "text/javascript", "application/javascript", "module"}


@lru_cache(maxsize=1)
def node_available() -> bool:
    try:
        return subprocess.run(["node", "--version"], capture_output=True).returncode == 0
    except OSError:
        return False


class Parser(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.stack: list[tuple[str, int]] = []
        self.found: list[tuple[int, str]] = []
        self.scripts: list[tuple[int, str, str]] = []  # (line, type, text)
        self._script = None

    def handle_starttag(self, tag, attrs):
        if tag not in STRICT:
            return
        line = self.getpos()[0]
        self.stack.append((tag, line))
        if tag == "script":
            a = dict(attrs)
            self._script = None if a.get("src") else [line, (a.get("type") or "").strip().lower(), ""]

    def handle_data(self, data):
        if self._script is not None and self.stack and self.stack[-1][0] == "script":
            self._script[2] += data

    def handle_endtag(self, tag):
        if tag not in STRICT:
            return
        line = self.getpos()[0]
        if not self.stack:
            self.found.append((line, f"stray </{tag}>"))
            return
        top, opened = self.stack[-1]
        if top == tag:
            self.stack.pop()
            if tag == "script" and self._script is not None:
                self.scripts.append(tuple(self._script))
                self._script = None
            return
        self.found.append((line, f"</{tag}> at line {line} closes <{top}> opened at line {opened}"))
        if any(t == tag for t, _ in self.stack):
            while self.stack and self.stack[-1][0] != tag:
                self.stack.pop()
            self.stack.pop()


def check_script(kind: str, text: str):
    """Return a problem string for one inline script, or None."""
    if kind == "application/ld+json":
        try:
            json.loads(text)
        except ValueError as e:
            return f"inline JSON-LD does not parse ({e.msg})"
        return None
    if kind not in JS_TYPES or not node_available():
        return None
    suffix = ".mjs" if kind == "module" else ".js"
    with tempfile.NamedTemporaryFile("w", suffix=suffix, delete=False) as f:
        f.write(text)
    try:
        r = subprocess.run(["node", "--check", f.name], capture_output=True, text=True)
    finally:
        Path(f.name).unlink()
    if r.returncode != 0:
        err = next((ln for ln in r.stderr.splitlines() if "Error" in ln), "syntax error")
        return f"inline script fails node --check ({err.strip()})"
    return None


def display(path: Path) -> str:
    try:
        return str(path.resolve().relative_to(Path.cwd()))
    except ValueError:
        return str(path)


def problems(paths):
    noted = False
    for path in paths:
        p = Parser()
        p.feed(path.read_text(encoding="utf-8"))
        p.close()
        name = display(path)
        found = list(p.found)
        found += [(line, f"<{tag}> opened at line {line} is never closed") for tag, line in p.stack]
        for line, kind, text in p.scripts:
            if kind in JS_TYPES and not node_available() and not noted:
                print("check-html: node not found; skipping node --check on inline scripts",
                      file=sys.stderr)
                noted = True
            msg = check_script(kind, text)
            if msg:
                found.append((line, msg))
        for line, msg in sorted(found):
            yield f"{name}:{line}: {msg}"


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("pages", nargs="*", type=Path)
    pages = ap.parse_args(argv).pages or sorted((ROOT / "site").glob("*.html"))
    found = list(problems(pages))
    for p in found:
        print(f"check-html: {p}", file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
