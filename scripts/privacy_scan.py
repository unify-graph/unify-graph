#!/usr/bin/env python3
"""Privacy and secrets scan (ticket 39). Stdlib only; run with python3 -I.

Usage (staged/tree/rev inside the git repo to scan; dir anywhere):
  privacy_scan.py staged         staged content (pre-commit hook, via check-fast)
  privacy_scan.py tree           tracked and untracked (not ignored) files in the
                                 working tree (just check)
  privacy_scan.py rev <rev>      every blob and commit message reachable from <rev>
                                 (scripts/publish_verify.sh)
  privacy_scan.py dir <path>     every file under <path>, gitignored or not: built
                                 output such as site/data (just privacy-site, ticket 69)
  --show-hashes                  add the key_hash to each withheld-name finding, so
                                 a reviewer can allowlist it; never prints the name

Fails (exit 1) on:
  - a withheld candidate name: a record in .kb/candidates.cue with a key_hash
    (hashed or protected, ADR-009/ADR-011), resolved through the gitignored
    .kb/candidates.local.cue. Whole names as written (case-sensitive, at word
    boundaries, two tokens or more), plus the normalised key form. Hashes in
    .kb/privacy-allowlist.cue are approved for publication and skipped. Without
    the local file this class is skipped with a note in CI only; anywhere else the
    scan fails and points at `just setup` (ticket 59).
  - an @duck.com address;
  - a NAME_TOKEN= / NAME_KEY= / NAME_SECRET= assignment with a real value
    (placeholders such as <token>, ${VAR}, $(cmd) or a value ending in "..." pass);
  - any value of 8+ characters from ${UNIFY_SECRETS_DIR:-~/.config/unify-graph}/*.env
    (skipped with a note when that directory is absent);
  - a candidates.local.cue in the scanned content.

Prints counts and file:line only, never the matched name or secret.
UNIFY_PRIVACY_KB overrides the .kb dir (default: this repo's .kb), for tests.
Exit 0 = clean, 1 = findings, 2 = usage or git error.
"""
import json
import os
import re
import subprocess
import sys
from collections import Counter
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
LOCAL_NAME = "candidates.local.cue"
# Same parse as scripts/candidate_sweep.py's load_local (the format it writes).
LOCAL_RE = re.compile(r"^_candidatesLocal: (\{.*\})\s*$", re.S | re.M)
KEY_HASH_RE = re.compile(r'key_hash:\s*"(sha256:[0-9a-f]{64})"')
ALLOW_RE = re.compile(r'^\s*"(sha256:[0-9a-f]{64})"\s*:', re.M)

DUCK_RE = re.compile(r"[A-Za-z0-9._%+-]+@duck\.com\b", re.I)
ASSIGN_RE = re.compile(r"(?<![A-Za-z0-9_])[A-Z][A-Z0-9_]*_(?:TOKEN|KEY|SECRET)=([^\s;,)]*)")
ENV_LINE_RE = re.compile(r"^\s*(?:export\s+)?[A-Za-z_][A-Za-z0-9_]*\s*=\s*(.*?)\s*$")
MIN_SECRET = 8

W_NAME, W_DUCK, W_ASSIGN, W_ENV, W_LOCAL = (
    "withheld name", "duck.com address", "token/key/secret assignment", "env value",
    "local names file")


CI_VARS = ("CI", "GITHUB_ACTIONS", "FORGEJO_ACTIONS", "GITEA_ACTIONS")


def in_ci():
    """The Forgejo runner sets CI=true (and GITHUB_ACTIONS=true); CI has no names file by design."""
    return any(os.environ.get(v, "").lower() not in ("", "0", "false") for v in CI_VARS)


def note(msg):
    print(f"privacy-scan: note: {msg}", file=sys.stderr)


# ── what to look for ─────────────────────────────────────────────

def trie_regex(words):
    """One regex matching any of `words`, built as a character trie (fast for
    thousands of literals, unlike a flat alternation)."""
    trie = {}
    for w in words:
        node = trie
        for ch in w:
            node = node.setdefault(ch, {})
        node[""] = {}

    def walk(node):
        # A space in a name matches any whitespace run (double spaces, line breaks).
        alts = [(r"\s+" if ch == " " else re.escape(ch)) + walk(sub)
                for ch, sub in sorted(node.items()) if ch]
        if not alts:
            return ""
        s = alts[0] if len(alts) == 1 else "(?:" + "|".join(alts) + ")"
        if "" in node:
            s = "(?:" + s + ")?"
        return s

    return re.compile(r"(?<!\w)(?:" + walk(trie) + r")(?!\w)")


def load_withheld(kb):
    """{pattern string: (key_hash, is_key_form)} for every committed hashed record, or None
    when the local names file is absent."""
    local_path = kb / LOCAL_NAME
    if not local_path.is_file():
        return None
    m = LOCAL_RE.search(local_path.read_text(encoding="utf-8"))
    if not m:
        sys.exit(f"privacy-scan: cannot parse {local_path}; expected the format "
                 "scripts/candidate_sweep.py writes")
    local = json.loads(m.group(1))
    cands = kb / "candidates.cue"
    committed = set(KEY_HASH_RE.findall(cands.read_text(encoding="utf-8"))) if cands.is_file() else set()
    allow_path = kb / "privacy-allowlist.cue"
    allowed = set(ALLOW_RE.findall(allow_path.read_text(encoding="utf-8"))) if allow_path.is_file() else set()
    out = {}
    for section in ("hashed", "protected"):
        for h, rec in (local.get(section) or {}).items():
            if h not in committed or h in allowed:
                continue
            name, key = " ".join((rec.get("name") or "").split()), rec.get("key") or ""
            if len(name.split()) >= 2:
                out[name] = (h, False)
            if len(key.split("_")) >= 2:
                out[key] = (h, True)
    return out


def load_env_secrets():
    """Set of secret values, or None when the secrets dir is absent."""
    d = Path(os.environ.get("UNIFY_SECRETS_DIR")
             or Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config") / "unify-graph")
    if not d.is_dir():
        return None
    vals = set()
    for f in sorted(d.glob("*.env")):
        for ln in f.read_text(encoding="utf-8", errors="replace").splitlines():
            if ln.lstrip().startswith("#"):
                continue
            m = ENV_LINE_RE.match(ln)
            if m:
                v = m.group(1)
                if len(v) >= 2 and v[0] == v[-1] and v[0] in "'\"":
                    v = v[1:-1]
                if len(v) >= MIN_SECRET:
                    vals.add(v)
    return vals


def is_placeholder(v):
    v = v.strip("'\"`")
    v = re.split(r"['\"`]", v, maxsplit=1)[0]
    return not v or v[0] in "$<{" or v.endswith(("...", "\u2026"))


class Scanner:
    def __init__(self, show_hashes=False):
        kb = Path(os.environ.get("UNIFY_PRIVACY_KB") or REPO / ".kb")
        withheld = load_withheld(kb)
        if withheld is None:
            if not in_ci():     # ticket 59: a worktree without the link must not pass silently
                sys.exit(f"privacy-scan: local names file absent ({kb / LOCAL_NAME}), so withheld "
                         "names can't be checked. Run `just setup` (or `just names-link`) in this "
                         "worktree. Only CI skips this class.")
            note(f"local names file absent ({kb / LOCAL_NAME}); withheld-name check skipped (CI)")
            self.names, self.name_re = {}, None
        else:
            self.names = withheld
            self.name_re = trie_regex(withheld) if withheld else None
        self.secrets = load_env_secrets()
        if self.secrets is None:
            note("secrets dir absent; env-value check skipped")
            self.secrets = set()
        self.show_hashes = show_hashes
        self.findings = []          # (where, line, kind, extra)

    def add(self, where, text, pos, kind, extra=""):
        line = text.count("\n", 0, pos) + 1
        self.findings.append((where, line, kind, extra))

    def path(self, where):
        if Path(where).name == LOCAL_NAME:
            self.findings.append((where, 0, W_LOCAL, ""))

    def file(self, where, f):
        """Scan one file on disk at path `f`, reported as `where`; symlinks are not followed.
        True when its content was read."""
        self.path(where)
        if f.is_file() and not f.is_symlink():
            self.text(where, f.read_bytes())
            return True
        return False

    def text(self, where, data):
        if b"\0" in data[:8000]:
            return
        text = data.decode("utf-8", errors="replace")
        if self.name_re is not None:
            for m in self.name_re.finditer(text):
                h, key_form = self.names[" ".join(m.group(0).split())]
                extra = " (key form)" if key_form else ""
                if self.show_hashes:
                    extra += f" [{h}]"
                self.add(where, text, m.start(), W_NAME, extra)
        if "@" in text:
            for m in DUCK_RE.finditer(text):
                self.add(where, text, m.start(), W_DUCK)
        for m in ASSIGN_RE.finditer(text):
            if not is_placeholder(m.group(1)):
                self.add(where, text, m.start(), W_ASSIGN)
        for s in self.secrets:
            i = text.find(s)
            while i >= 0:
                self.add(where, text, i, W_ENV)
                i = text.find(s, i + 1)

    def report(self, label):
        for where, line, kind, extra in sorted(set(self.findings)):
            loc = f"{where}:{line}" if line else where
            print(f"privacy-scan: {loc}: {kind}{extra}", file=sys.stderr)
        counts = Counter(k for _, _, k, _ in set(self.findings))
        total = sum(counts.values())
        detail = ", ".join(f"{k}: {n}" for k, n in sorted(counts.items()))
        print(f"privacy-scan: {label}: {total} findings" + (f" ({detail})" if detail else ""),
              file=sys.stderr)
        return 1 if total else 0


# ── git plumbing ─────────────────────────────────────────────────

def git(*args, data=None):
    out = subprocess.run(["git", *args], input=data, capture_output=True)
    if out.returncode:
        sys.stderr.write(out.stderr.decode(errors="replace"))
        sys.exit(2)
    return out.stdout


def cat_blobs(oids):
    """Yield (oid, bytes) for each blob id, through one cat-file --batch.
    A missing object (shallow or partial clone) is a git error: exit 2."""
    if not oids:
        return
    raw = git("cat-file", "--batch", data=("\n".join(oids) + "\n").encode())
    i = 0
    while i < len(raw):
        nl = raw.index(b"\n", i)
        head = raw[i:nl].decode().split()
        if len(head) != 3:
            print(f"privacy-scan: git object {head[0][:10]} is missing; cannot scan", file=sys.stderr)
            sys.exit(2)
        oid, _typ, size = head
        start = nl + 1
        yield oid, raw[start:start + int(size)]
        i = start + int(size) + 1


def raw_blobs(*diff_args):
    """({blob oid: [paths]}, [paths]) from `git <diff_args> --raw -z`: every
    path a diff adds or changes, and the regular-file blobs it writes there."""
    out = git(*diff_args, "--raw", "-z", "--no-abbrev", "--no-renames").decode("utf-8", "surrogateescape")
    fields = out.split("\0")
    blobs, paths = {}, []
    i = 0
    while i < len(fields) - 1:
        meta = fields[i].lstrip("\n")
        if not meta.startswith(":"):
            i += 1
            continue
        _old_mode, new_mode, _old, new, status = meta[1:].split()
        path = fields[i + 1]
        i += 2
        if status.startswith("D") or set(new) == {"0"}:
            continue
        paths.append(path)
        if new_mode.startswith("100"):           # regular file (not a link or submodule)
            blobs.setdefault(new, []).append(path)
    return blobs, paths


def scan_tree(sc):
    files = [p for p in git("ls-files", "-z", "--cached", "--others", "--exclude-standard").decode().split("\0") if p]
    for p in files:
        sc.file(p, Path(p))
    return f"tree ({len(files)} files)"


def scan_staged(sc):
    blobs, paths = raw_blobs("diff", "--cached")
    for p in paths:
        sc.path(p)
    for oid, data in cat_blobs(list(blobs)):
        for p in blobs[oid]:
            sc.text(p, data)
    return f"staged ({len(paths)} files)"


def scan_rev(sc, rev):
    git("rev-parse", "-q", "--verify", f"{rev}^{{commit}}")
    # Every blob a commit wrote (root commit and merge resolutions included),
    # under every path it was written at.
    blobs, paths = raw_blobs("log", "-m", "--root", "--format=", rev)
    for p in sorted(set(paths)):
        sc.path(p)
    for oid, data in cat_blobs(list(blobs)):
        for p in sorted(set(blobs[oid])):
            sc.text(f"{p} (blob {oid[:10]})", data)
    log = git("log", "--format=%H%x00%B%x00", rev).decode("utf-8", errors="replace")
    parts = log.split("\0")
    commits = 0
    for h, msg in zip(parts[0::2], parts[1::2]):
        commits += 1
        sc.text(f"commit message {h.strip()[:10]}", msg.encode())
    return f"rev {rev} ({commits} commits, {len(blobs)} blobs)"


def scan_dir(sc, root):
    """Every regular file under `root` (symlinks not followed), git status ignored."""
    base = Path(root)
    if not base.is_dir():
        print(f"privacy-scan: {root}: not a directory", file=sys.stderr)
        sys.exit(2)
    n = 0
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames.sort()
        for name in sorted(filenames):
            f = Path(dirpath) / name
            n += sc.file(f.as_posix(), f)
    return f"dir {root} ({n} files)"


def main(argv):
    show = "--show-hashes" in argv
    args = [a for a in argv if a != "--show-hashes"]
    if not args or args[0] not in ("staged", "tree", "rev", "dir") \
            or (args[0] in ("rev", "dir")) != (len(args) == 2) or len(args) > 2:
        print(__doc__, file=sys.stderr)
        return 2
    if args[0] == "dir":        # no git needed: paths are relative to the current directory
        sc = Scanner(show_hashes=show)
        return sc.report(scan_dir(sc, args[1]))
    top = git("rev-parse", "--show-toplevel").decode().strip()
    os.chdir(top)
    sc = Scanner(show_hashes=show)
    if args[0] == "tree":
        label = scan_tree(sc)
    elif args[0] == "staged":
        label = scan_staged(sc)
    else:
        label = scan_rev(sc, args[1])
    return sc.report(label)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
