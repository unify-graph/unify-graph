"""Shared cache root for the sweep scripts (ticket 42).

Every script that keeps downloaded or extracted data asks this module for its
cache directory, so all worktrees share one copy:

    root      $UNIFY_CACHE_DIR, default ~/.cache/unify-graph (mode 700)
    <name>    root/<name>, e.g. root/doj-ocr, root/oversight
    .cache    a gitignored per-worktree symlink to root (`just cache-link`)

Fallback: a worktree that has not been linked yet still has a real .cache/
directory. When root/<name> does not exist but .cache/<name> does, that copy is
used and a warning says to run `just cache-link`, so an unlinked worktree never
silently re-fetches (CourtListener cold ~1 h; Exposed and SEC are rate-limited).

    python3 -I scripts/_cache.py link     # migrate .cache/ into root, then link
    python3 -I scripts/_cache.py status   # size, newest file, pin check per cache

Both commands print paths, sizes and dates only, never file contents.
See docs/agents/shared-cache.md.
"""
from __future__ import annotations

import filecmp
import hashlib
import json
import os
import pathlib
import shutil
import stat
import subprocess
import sys
from datetime import datetime, timezone

ENV = "UNIFY_CACHE_DIR"
DEFAULT = "~/.cache/unify-graph"
REPO = pathlib.Path(__file__).resolve().parent.parent
CONFLICTS = "conflicts"
_warned = set()


def root(env=None) -> pathlib.Path:
    """The shared cache root (not created)."""
    env = os.environ if env is None else env
    return pathlib.Path(env.get(ENV) or DEFAULT).expanduser()


def ensure_root(base=None) -> pathlib.Path:
    """Create the root with mode 700 if it is missing; return it."""
    base = pathlib.Path(base) if base is not None else root()
    if not base.exists():
        base.mkdir(parents=True, mode=0o700)
        os.chmod(base, 0o700)  # mkdir's mode is masked by the umask
    return base


def cache_dir(name, repo=REPO, base=None) -> pathlib.Path:
    """The directory for cache `name`: base/name, or the unlinked worktree's
    .cache/name when only that exists (with a warning). Not created; the root
    is created (mode 700) so a later mkdir(parents=True) cannot make it 0755."""
    base = pathlib.Path(base) if base is not None else root()
    shared = base / name
    legacy = pathlib.Path(repo) / ".cache"
    if not shared.exists() and not legacy.is_symlink() and (legacy / name).is_dir():
        if name not in _warned:
            _warned.add(name)
            print(f"warning: using this worktree's {legacy / name}; run `just cache-link` "
                  f"to move it into the shared {display(base)}", file=sys.stderr)
        return legacy / name
    if shared.exists() and not legacy.is_symlink() and (legacy / name).is_dir() \
            and name not in _warned:
        _warned.add(name)
        print(f"warning: this worktree's {legacy / name} is NOT used (the shared "
              f"{display(shared)} exists); run `just cache-link` to merge it", file=sys.stderr)
    try:
        ensure_root(base)
    except OSError:
        pass  # read-only home etc.: the caller's own mkdir/read reports it
    return shared


def display(path) -> str:
    """A path for messages, with $HOME shown as ~."""
    p, home = str(path), str(pathlib.Path.home())
    return "~" + p[len(home):] if p == home or p.startswith(home + os.sep) else p


# --- migration (`just cache-link`) -------------------------------------------

def _same(a: pathlib.Path, b: pathlib.Path) -> bool:
    if a.is_symlink() or b.is_symlink():
        return a.is_symlink() and b.is_symlink() and os.readlink(a) == os.readlink(b)
    return a.is_file() and b.is_file() and filecmp.cmp(a, b, shallow=False)


def _entries(src: pathlib.Path):
    """Files and symlinks under src (symlinked dirs are not followed), as
    paths relative to src, sorted."""
    out = []
    for d, dirs, files in os.walk(src):
        dp = pathlib.Path(d)
        for n in dirs:
            if (dp / n).is_symlink():
                out.append((dp / n).relative_to(src))
        out += [(dp / n).relative_to(src) for n in files]
    return sorted(out)


def migrate(src, dst, tag, ts) -> dict:
    """Merge the tree src into dst. A file missing in dst is moved there; a
    byte-identical one is removed from src (verified duplicate); a differing
    one is moved to dst/conflicts/<tag>-<ts>/<rel>. Nothing else is removed.
    Then empty directories under src are removed."""
    src, dst = pathlib.Path(src), pathlib.Path(dst)
    rep = {"moved": 0, "moved_bytes": 0, "duplicates": 0, "duplicate_bytes": 0, "conflicts": []}
    for rel in _entries(src):
        s, t = src / rel, dst / rel
        size = s.lstat().st_size
        if not t.exists() and not t.is_symlink():
            t.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(s), str(t))
            rep["moved"] += 1
            rep["moved_bytes"] += size
        elif _same(s, t):
            s.unlink()
            rep["duplicates"] += 1
            rep["duplicate_bytes"] += size
        else:
            c = dst / CONFLICTS / f"{tag}-{ts}" / rel
            c.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(s), str(c))
            rep["conflicts"].append((str(rel), c))
    for d, _dirs, _files in sorted(os.walk(src), key=lambda w: -len(w[0])):
        if pathlib.Path(d) != src:
            try:
                os.rmdir(d)
            except OSError:
                pass
    return rep


def _mode_warning(base: pathlib.Path):
    try:
        os.chmod(base, 0o700)
    except OSError:
        pass
    mode = stat.S_IMODE(base.stat().st_mode)
    if mode != 0o700:
        return (f"warning: {display(base)} is mode {mode:o}, not 700 (a filesystem without "
                f"permission modes, such as /mnt/*?); caches may hold sensitive text")
    return None


def link(repo=REPO, base=None, now=None, out=print) -> int:
    """Move this worktree's .cache/ into the shared root and replace it with a
    symlink. Idempotent. Returns an exit code."""
    repo = pathlib.Path(repo)
    base = pathlib.Path(base) if base is not None else root()
    base = ensure_root(base)
    w = _mode_warning(base)
    if w:
        out(w)
    legacy = repo / ".cache"
    target = base.resolve()
    if legacy.is_symlink():
        if legacy.resolve() == target:
            if os.readlink(legacy) != str(base):
                legacy.unlink()
                legacy.symlink_to(base)
            out(f"cache-link: {legacy} -> {display(base)} (already linked)")
            return 0
        out(f"cache-link: {legacy} is a symlink to {os.readlink(legacy)}, not to "
            f"{display(base)}; left alone. Run `just cache-link` in the worktree that owns "
            f"that directory first, then here again.")
        return 1
    if legacy.exists() and not legacy.is_dir():
        out(f"cache-link: {legacy} is not a directory or symlink; left alone")
        return 1
    if legacy.is_dir():
        if target == legacy.resolve() or legacy.resolve() in target.parents:
            out(f"cache-link: {ENV} points inside {legacy}; refusing")
            return 1
        ts = (now or datetime.now(timezone.utc)).strftime("%Y%m%dT%H%M%SZ")
        rep = migrate(legacy, base, repo.name, ts)
        out(f"cache-link: moved {rep['moved']} files ({rep['moved_bytes'] / 1e6:.1f} MB) into "
            f"{display(base)}; removed {rep['duplicates']} byte-identical duplicates "
            f"({rep['duplicate_bytes'] / 1e6:.1f} MB)")
        for rel, c in rep["conflicts"]:
            out(f"cache-link: CONFLICT {rel} differs from the shared copy; kept both, "
                f"this worktree's is {display(c)}")
        if any(legacy.iterdir()):
            out(f"cache-link: {legacy} is not empty after the merge; not linked")
            return 1
        legacy.rmdir()
    legacy.symlink_to(base)
    out(f"cache-link: {legacy} -> {display(base)}")
    return 0


# --- status (`just cache-status`) --------------------------------------------

def _sha256(path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def _sidecar(path, pattern, meta_for):
    """Each data file against the sha256 in its provenance sidecar."""
    files = sorted(path.glob(pattern))
    if not files:
        return "no data file"
    bad = []
    for f in files:
        try:
            want = json.loads(meta_for(f).read_text())["sha256"]
        except (OSError, ValueError, KeyError):
            bad.append(f"{f.name}: no sidecar sha256")
            continue
        if _sha256(f) != want:
            bad.append(f"{f.name}: MISMATCH")
    return "; ".join(bad) if bad else f"sidecar ok ({len(files)} file{'s' * (len(files) > 1)})"


def _pin_doj_ocr(path):
    import _doj_ocr
    try:
        _doj_ocr.verify_cache(path)
    except _doj_ocr.CacheError as e:
        return f"MISMATCH: {e}"
    return f"pinned ok ({len(_doj_ocr.PINS)} files at {_doj_ocr.REVISION[:12]})"


def _pin_file(path, name, digest):
    f = path / name
    if not f.is_file():
        return f"{name} missing"
    return f"pinned ok ({name})" if _sha256(f) == digest else f"MISMATCH: {name}"


def _pin_doj_rescan(path):
    import doj_rescan_mirror as m
    return _pin_file(path, m.ASSET, m.DIGEST)


def _pin_oversight(path):
    import house_oversight_sweep as h
    return _pin_file(path, h.LOAD_FILE["name"], h.LOAD_FILE["sha256"])


PIN_CHECKS = {
    "doj-ocr": _pin_doj_ocr,
    "doj-rescan": _pin_doj_rescan,
    "oversight": _pin_oversight,
    "exposed": lambda p: _sidecar(p, "persons-????-??-??.csv", lambda f: f.with_suffix(".json")),
    "rhowardstone": lambda p: _sidecar(p, "persons_registry-????-??-??.json",
                                       lambda f: f.with_suffix(".meta.json")),
}


def _walk_stats(path: pathlib.Path):
    size = count = 0
    newest = None
    for d, _dirs, files in os.walk(path):
        for n in files:
            st = os.lstat(os.path.join(d, n))
            size += st.st_size
            count += 1
            newest = st.st_mtime if newest is None else max(newest, st.st_mtime)
    return size, count, newest


def _human(n: int) -> str:
    for unit in ("B", "K", "M", "G"):
        if n < 1024 or unit == "G":
            return f"{n:.0f}{unit}" if unit == "B" else f"{n:.1f}{unit}"
        n /= 1024


def unlinked_worktrees(repo=REPO):
    """Other worktrees of this repo whose .cache is still a real directory:
    [(path, [cache names], total bytes)]. Their caches are invisible from here
    until someone runs `just cache-link` there (ticket 62)."""
    r = subprocess.run(["git", "-C", str(repo), "worktree", "list", "--porcelain"],
                       capture_output=True, text=True)
    if r.returncode:
        return []
    here = pathlib.Path(repo).resolve()
    found = []
    for line in r.stdout.splitlines():
        if not line.startswith("worktree "):
            continue
        wt = pathlib.Path(line[len("worktree "):])
        c = wt / ".cache"
        if wt.resolve() == here or c.is_symlink() or not c.is_dir():
            continue
        names = sorted(d.name for d in c.iterdir() if d.is_dir() and not d.is_symlink())
        if names:
            found.append((wt, names, sum(_walk_stats(c / n)[0] for n in names)))
    return found


def _report_unlinked(base, out, repo=REPO):
    rows = unlinked_worktrees(repo)
    if not rows:
        return
    have = {d.name for d in base.iterdir()} if base.is_dir() else set()
    out(f"unlinked worktree caches ({len(rows)}): `just cache-link` in each moves them into the root")
    for wt, names, size in rows:
        missing = [n for n in names if n not in have]
        note = f"; only copy of: {', '.join(missing)}" if missing else ""
        out(f"  {display(wt)}  {_human(size)}  {', '.join(names)}{note}")


def status(repo=REPO, base=None, out=print, pins=None) -> int:
    """One line per cache under the root. Returns 1 when a pin check fails."""
    repo = pathlib.Path(repo)
    base = pathlib.Path(base) if base is not None else root()
    pins = PIN_CHECKS if pins is None else pins
    legacy = repo / ".cache"
    if legacy.is_symlink():
        state = ("linked" if legacy.resolve() == base.resolve()
                 else f"symlink to {os.readlink(legacy)}, NOT the root")
    elif legacy.is_dir():
        state = "a real directory: run `just cache-link`"
    else:
        state = "missing: run `just cache-link`"
    if not base.is_dir():
        out(f"cache root {display(base)} does not exist (run `just cache-link`); .cache is {state}")
        return 0
    mode = stat.S_IMODE(base.stat().st_mode)
    out(f"cache root {display(base)} (mode {mode:o}{'' if mode == 0o700 else ', expected 700'}); "
        f"this worktree's .cache is {state}")
    rc = 0
    rows = []
    for d in sorted(p for p in base.iterdir() if p.is_dir() and not p.is_symlink()):
        size, count, newest = _walk_stats(d)
        date = datetime.fromtimestamp(newest, timezone.utc).strftime("%Y-%m-%d") if newest else "-"
        check = pins.get(d.name)
        if check is None:
            pin = "no pin"
        else:
            try:
                pin = check(d)
            except Exception as e:  # a pin check must not hide the other rows
                pin = f"check failed: {type(e).__name__}: {e}"
        if "MISMATCH" in pin or pin.startswith("check failed"):
            rc = 1
        rows.append((d.name, _human(size), str(count), date, pin))
    if not rows:
        out("  (no caches yet)")
        _report_unlinked(base, out, repo)
        return rc
    head = ("cache", "size", "files", "newest", "pin")
    w = [max(len(r[i]) for r in rows + [head]) for i in range(4)]
    for r in [head] + rows:
        out("  " + "  ".join(r[i].ljust(w[i]) if i == 0 else r[i].rjust(w[i]) for i in range(4))
            + "  " + r[4])
    _report_unlinked(base, out, repo)
    return rc


# --- shared venv (`just setup`, ticket 59) ----------------------------------

VENV = "venv"
# pypdf: house_oversight_sweep.py. playwright: site_smoke.py (ticket 83); its
# Chromium needs `python -m playwright install --only-shell chromium` once and
# the system's libnss3. Neither is needed by CI's build.
VENV_EXTRAS = ["pypdf", "playwright==1.65.3"]


def _venv_stamp(repo) -> str:
    req = (pathlib.Path(repo) / "requirements.txt").read_bytes()
    return hashlib.sha256(req + b"\n" + " ".join(VENV_EXTRAS).encode()).hexdigest()


def venv(repo=REPO, base=None, out=print, python=None, run=subprocess.run) -> int:
    """One venv for every worktree at <root>/venv, built from requirements.txt
    plus VENV_EXTRAS and rebuilt when they change; .venv links to it. A real
    .venv directory is left alone. Returns an exit code."""
    repo = pathlib.Path(repo)
    base = ensure_root(pathlib.Path(base) if base is not None else root())
    env_dir, stamp = base / VENV, base / VENV / ".unify-requirements"
    link = repo / ".venv"
    if link.exists() and not link.is_symlink():
        out(f"venv: {link} is a real directory; left alone (remove it to use the shared venv)")
        return 0
    want = _venv_stamp(repo)
    if not (stamp.is_file() and stamp.read_text().strip() == want):
        py = python or sys.executable
        out(f"venv: building {display(env_dir)} with {py}")
        for cmd in ([py, "-m", "venv", "--clear", str(env_dir)],
                    [str(env_dir / "bin" / "python"), "-m", "pip", "install", "-q", "--disable-pip-version-check",
                     "-r", str(repo / "requirements.txt"), *VENV_EXTRAS]):
            r = run(cmd)
            if r.returncode:
                out(f"venv: {' '.join(cmd[:4])} failed")
                return 1
        stamp.write_text(want + "\n")
    else:
        out(f"venv: {display(env_dir)} is current")
    if link.is_symlink() and link.resolve() != env_dir.resolve():
        link.unlink()
    if not link.is_symlink():
        link.symlink_to(env_dir)
    out(f"venv: {link} -> {display(env_dir)}")
    return 0


def main(argv=None) -> int:
    argv = sys.argv[1:] if argv is None else argv
    if argv == ["link"]:
        return link()
    if argv == ["venv"]:
        return venv()
    if argv == ["status"]:
        return status()
    if argv == ["root"]:
        print(root())
        return 0
    print("usage: _cache.py link|venv|status|root", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))  # -I drops the script dir
    sys.exit(main())
