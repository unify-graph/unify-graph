"""Private wording check for the publish gate (ticket 73).

Usage: python3 -I scripts/private_terms.py <rev> <rules-dir> [--paths-from FILE]    (run inside the repo)

Scans every file in the tree of <rev> (the tip tree only: history is covered by
the replace-text/replace-message rules and the privacy scan in publish_verify.sh)
against <rules-dir>/private-terms.txt, which lives outside the repository:

    UTF-8, one term per line; blank lines and lines starting with '#' ignored;
    plain lines are case-insensitive substring matches; lines starting with 're:'
    are Python regular expressions, matched case-insensitively.

Reports file:line and a count, never the matched term or the line text. A path
that itself matches is reported as "tree entry N" and its own content hits use
the same label, so the path is never printed either.

Exit 0 = no hit (or no wordlist: a note, then skipped), 1 = hits or an invalid
rule, 2 = usage or git error.
"""
import re
import subprocess
import sys
from pathlib import Path

RULES_FILE = "private-terms.txt"


def say(msg):
    print(f"private-terms: {msg}", file=sys.stderr)


def load_rules(path):
    """Return (matchers, bad) where each matcher is a callable str -> bool."""
    matchers, bad = [], 0
    text = path.read_text(encoding="utf-8")
    for i, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("re:"):
            try:
                pat = re.compile(line[3:], re.IGNORECASE)
            except re.error:
                say(f"rule {i} is not a valid pattern")
                bad = 1
                continue
            matchers.append(lambda s, p=pat: p.search(s) is not None)
        else:
            term = line.casefold()
            matchers.append(lambda s, t=term: t in s.casefold())
    return matchers, bad


def tree_blobs(rev):
    """Yield (path, blob-id) for every blob in the tree of rev."""
    out = subprocess.run(["git", "ls-tree", "-r", "-z", "--full-tree", rev],
                         capture_output=True, check=True).stdout
    for entry in out.split(b"\0"):
        if not entry:
            continue
        meta, path = entry.split(b"\t", 1)
        _mode, kind, oid = meta.split()
        if kind == b"blob":   # submodule commits have no content here
            yield path.decode("utf-8", "surrogateescape"), oid.decode()


def read_blobs(oids):
    """Map blob id -> bytes, read in one git cat-file --batch call."""
    if not oids:
        return {}
    proc = subprocess.run(["git", "cat-file", "--batch"], input=b"".join(o.encode() + b"\n" for o in oids),
                          capture_output=True, check=True)
    data, pos, blobs = proc.stdout, 0, {}
    for oid in oids:
        nl = data.index(b"\n", pos)
        _oid, _kind, size = data[pos:nl].split()
        start = nl + 1
        blobs[oid] = data[start:start + int(size)]
        pos = start + int(size) + 1
    return blobs


def scan(rev, rules_dir, only=None):
    rules = Path(rules_dir) / RULES_FILE
    if not rules.is_file():
        say(f"note: no {RULES_FILE} in the publish rules dir; private wording check skipped")
        return 0
    matchers, bad = load_rules(rules)
    hit = lambda s: any(m(s) for m in matchers)   # noqa: E731
    entries = list(tree_blobs(rev))
    if only is not None:   # --paths-from: just these files (e.g. what a branch changes)
        entries = [(p, o) for p, o in entries if p in only]
    blobs = read_blobs(sorted({oid for _, oid in entries}))
    hits = 0
    for n, (path, oid) in enumerate(entries, 1):
        label = path
        if hit(path):
            label = f"tree entry {n}"
            say(f"{label}: path matches")
            hits += 1
        text = blobs[oid].decode("utf-8", "replace")
        for i, line in enumerate(text.splitlines(), 1):
            if hit(line):
                say(f"{label}:{i}")
                hits += 1
    if hits:
        say(f"{hits} hits for {RULES_FILE} in the tree of {rev} (terms not shown)")
    return 1 if hits or bad else 0


def main(argv):
    only = None
    if len(argv) == 5 and argv[3] == "--paths-from":
        with open(argv[4], encoding="utf-8") as f:
            only = {line.rstrip("\n") for line in f if line.strip()}
        argv = argv[:3]
    if len(argv) != 3:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    try:
        return scan(argv[1], argv[2], only)
    except subprocess.CalledProcessError as e:
        say(f"git failed: {' '.join(e.cmd[:3])}")
        return 2
    except UnicodeDecodeError:
        say(f"{RULES_FILE} is not valid UTF-8")
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
