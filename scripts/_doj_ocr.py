#!/usr/bin/env python3
"""kabasshouse DOJ OCR corpus (SRC-023, ADR-013): pins, cache check, name scan.

Pinned to one Hugging Face dataset commit; every file's sha256 is pinned too
(parquet: the LFS sha256 the Hub lists at that commit). Only the documents
layer plus LICENSE and PROVENANCE.md are ever fetched. The
recovered_redactions layer (ML-recovered text from under DOJ redaction bars)
is refused by path, because DOJ redacted victims' names.
"""
from __future__ import annotations

import hashlib
import json
import pathlib

REPO = pathlib.Path(__file__).resolve().parent.parent
CACHE = REPO / ".cache" / "doj-ocr"
MANIFEST = "manifest.json"

DATASET = "kabasshouse/epstein-data"
REVISION = "bd952b385b138bcf2d3405c5eac6baef05c8110b"
BASE_URL = f"https://huggingface.co/datasets/{DATASET}/resolve/{REVISION}/"

FORBIDDEN = "recovered_redactions"

# path -> sha256 at REVISION
PINS = {
    "LICENSE": "2aedecb023e418b891f37e0546cc1f1821cc1033976f103059ffb2ce7f1b588c",
    "PROVENANCE.md": "df60b367556d4b1da86142f73eede9a220de443f55ddc416b5a8405a2a93ec24",
    "data/documents/documents-00000-of-00015.parquet": "f7cbb617509ee7a80fba0131258a10c28540e88af6cc89f57d85cd2b4e5c582d",
    "data/documents/documents-00001-of-00015.parquet": "de6b953b10b7c127441fe01f98c1932dca33c0a0cc1ae89ad43088a8a4a5c7a6",
    "data/documents/documents-00002-of-00015.parquet": "20dcade7851269ecabfef1706bbd3c0d3b8d9b5d7c76de6127a384f096b4f1dc",
    "data/documents/documents-00003-of-00015.parquet": "40283258fd792d74b30cfac709be1580252fb0d3b755f794c3abe5e5018ef5bc",
    "data/documents/documents-00004-of-00015.parquet": "aa27211d9f5730e8585fee6ec413aecf27f5fe88d343294c15568df991a76a9b",
    "data/documents/documents-00005-of-00015.parquet": "335f064da47bffeacaded9fe1021b26d2481e88fb71915b01285ec883b6876a8",
    "data/documents/documents-00006-of-00015.parquet": "7e25f3d8f31833bf103173dad70e52ca54d7945d397f5cecd23588c4c2c6a6db",
    "data/documents/documents-00007-of-00015.parquet": "7377ed460a151f427f579b1eb9c92a234c07fedad7d36a7c4281506a5c418242",
    "data/documents/documents-00008-of-00015.parquet": "fc9acca031d217fa868f67f553ab0288bd89cc4a6db7d2e1af7e06276a63ecab",
    "data/documents/documents-00009-of-00015.parquet": "9906eafc719b8e7aaecb37ade579f1c9533251f6d1c750c26b60e7fa8429b54c",
    "data/documents/documents-00010-of-00015.parquet": "ae33ab97d51d377a3b106c5bea1dbf96455b16fc480c4065311744f82b0bf3a5",
    "data/documents/documents-00011-of-00015.parquet": "91bde7dd1f34d3735909af2dd55efe2422dab3aff5705a5596dc50e6fc59ddaf",
    "data/documents/documents-00012-of-00015.parquet": "6fef126f237dc9a910adc28a448a5ffd3d773cc4806159e7a95751cf088fe717",
    "data/documents/documents-00013-of-00015.parquet": "c6cf89ef12831f9240d1b4747d8014cd4961edc0a963eced9ba7c20861c71371",
    "data/documents/documents-00014-of-00015.parquet": "eade2f5a3e0b115bc1dc72a8c45e84e8dd2c03858b949bcf4728c479bcf3d5be",
}


class CacheError(Exception):
    """The local corpus cache is missing or does not match the pins."""


def url_for(rel: str) -> str:
    if FORBIDDEN in rel:
        raise ValueError(f"refusing {rel!r}: the {FORBIDDEN} layer is never used (ADR-013)")
    return BASE_URL + rel


def sha256_file(path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def verify_cache(cache=CACHE, pins=None):
    """Check the manifest and every file on disk against the pins. Returns the
    parquet paths, sorted. Raises CacheError with a fix-it message."""
    pins = PINS if pins is None else pins
    cache = pathlib.Path(cache)
    hint = "run python3 -I scripts/doj_ocr_fetch.py"
    try:
        manifest = json.loads((cache / MANIFEST).read_text())
    except FileNotFoundError:
        raise CacheError(f"no {cache / MANIFEST}; {hint}") from None
    except ValueError as e:
        raise CacheError(f"unreadable {cache / MANIFEST} ({e}); {hint}") from None
    if manifest.get("revision") != REVISION:
        raise CacheError(f"manifest revision {manifest.get('revision')!r} is not the pinned "
                         f"{REVISION}; {hint}")
    files = manifest.get("files") or {}
    for rel, want in sorted(pins.items()):
        got = (files.get(rel) or {}).get("sha256")
        if got != want:
            raise CacheError(f"manifest sha256 for {rel} is {got}, pinned {want}; {hint}")
        p = cache / rel
        if not p.is_file():
            raise CacheError(f"{p} is missing; {hint}")
        if sha256_file(p) != want:
            raise CacheError(f"{p} does not match its pinned sha256; {hint}")
    return sorted(cache / rel for rel in pins if rel.endswith(".parquet"))
