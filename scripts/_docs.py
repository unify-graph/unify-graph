#!/usr/bin/env python3
"""Document registry helper: who registers which #Document (ticket 28).

Several files in package creeps add entries under `documents:`. CUE unifies
them, so two files may add to the same ID, but two files that set the same
field (description, source, ...) to different values make `cue vet` fail.

Rule: a file *owns* a document ID when its entry sets any field other than
`mentions` or `mirror`. Every generator asks `owned_elsewhere(<its file>)`
before it writes, and for an ID that another file owns it writes only
`mentions` (see `stub_or_mentions`). So two generators never write
conflicting stubs, whichever runs first.

The registry is read per file (`cue export <file> -e documents`), which is
what gives ownership; `cue export -e documents .` would merge the files.

  python3 scripts/_docs.py          print owners per file and any conflicts
"""
from __future__ import annotations

import json
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Dict, Iterable, List, Optional, Set, Tuple

REPO_ROOT = Path(__file__).resolve().parent.parent

# Fields that add to a document without claiming it.
NON_OWNING = frozenset({"mentions", "mirror"})

_DOCS_BLOCK = re.compile(r"^documents\s*:", re.M)

Registry = Dict[str, Dict[str, dict]]  # file name -> {doc_id: body}


def _cue_cmd() -> List[str]:
    if shutil.which("mise"):
        return ["mise", "exec", "--", "cue"]
    return ["cue"]


def document_files(repo: Path = REPO_ROOT) -> List[str]:
    """Top-level *.cue files of the package that declare `documents:`."""
    return sorted(p.name for p in repo.glob("*.cue")
                  if _DOCS_BLOCK.search(p.read_text(encoding="utf-8")))


def load_registry(repo: Path = REPO_ROOT, exclude: Iterable[str] = ()) -> Registry:
    """{file name: {doc_id: body}} for every file that declares documents."""
    skip = set(exclude)
    reg: Registry = {}
    for name in document_files(repo):
        if name in skip:
            continue
        out = subprocess.run(_cue_cmd() + ["export", name, "-e", "documents"],
                             cwd=repo, check=True, capture_output=True, text=True)
        reg[name] = json.loads(out.stdout)
    return reg


def owns(body: dict) -> bool:
    """True when an entry sets a field other than mentions/mirror."""
    return any(k not in NON_OWNING for k in body)


def owners(reg: Registry) -> Dict[str, Set[str]]:
    """{doc_id: {files that own it}} (IDs with mentions/mirror only are absent)."""
    out: Dict[str, Set[str]] = {}
    for name, docs in reg.items():
        for doc_id, body in docs.items():
            if owns(body):
                out.setdefault(doc_id, set()).add(name)
    return out


def owned_by(own_file: str, reg: Optional[Registry] = None, repo: Path = REPO_ROOT) -> Set[str]:
    """IDs that `own_file` itself owns, as it stands on disk."""
    reg = load_registry(repo) if reg is None else reg
    return {d for d, body in reg.get(own_file, {}).items() if owns(body)}


def owned_elsewhere(own_file: str, reg: Optional[Registry] = None,
                    repo: Path = REPO_ROOT) -> Set[str]:
    """IDs owned by any file other than `own_file` (the caller's output)."""
    reg = load_registry(repo) if reg is None else reg
    return {d for d, files in owners(reg).items() if files - {own_file}}


def registered_ids(reg: Optional[Registry] = None, repo: Path = REPO_ROOT,
                   exclude: Iterable[str] = ()) -> Set[str]:
    """Every document ID that appears in any file not in `exclude`."""
    skip = set(exclude)
    reg = load_registry(repo, exclude=skip) if reg is None else reg
    return {d for name, docs in reg.items() if name not in skip for d in docs}


def stub_or_mentions(doc_id: str, stub: dict, foreign: Set[str]) -> dict:
    """The stub, or only its `mentions` when another file owns `doc_id`."""
    if doc_id in foreign:
        return {"mentions": stub.get("mentions", [])}
    return stub


def conflicts(reg: Registry) -> List[Tuple[str, str, Dict[str, object]]]:
    """(doc_id, field, {file: value}) where files disagree on a scalar field."""
    seen: Dict[Tuple[str, str], Dict[str, object]] = {}
    for name, docs in reg.items():
        for doc_id, body in docs.items():
            for field, value in body.items():
                if not isinstance(value, (dict, list)):
                    seen.setdefault((doc_id, field), {})[name] = value
    return sorted((d, f, v) for (d, f), v in seen.items()
                  if len({json.dumps(x) for x in v.values()}) > 1)


def main() -> int:
    reg = load_registry()
    own = owners(reg)
    for name in sorted(reg):
        n_own = sum(1 for files in own.values() if name in files)
        print(f"{name}: {len(reg[name])} entries, owns {n_own}")
    multi = sorted(d for d, files in own.items() if len(files) > 1)
    print(f"IDs owned by more than one file: {len(multi)} {multi}")
    bad = conflicts(reg)
    for row in bad:
        print("CONFLICT", row)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
