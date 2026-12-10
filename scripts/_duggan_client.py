#!/usr/bin/env python3
"""Small DugganUSA name-search client for the candidate sweep (ADR-011).

Bounded corroboration only: scripts/candidate_sweep.py asks for at most the
top 100 pending candidates by Epstein Exposed doc count. Only EFTA IDs (DOJ's
own identifiers) leave this module; DugganUSA text is never returned to the
caller or written to a tracked file (ADR-010).

Authentication: anonymous access was disabled by DugganUSA. The key is read
from $DUGGAN_API_KEY or from a local env file outside the repo
(`DUGGAN_API_KEY=dugusa_...`), sent as `Authorization: Bearer`. Free keys
allow 10 queries a day; the client stops at the first 429 and the cache lets
the next run resume.

Cache: one JSON file per query in the gitignored .cache/duggan-names/. The
file name is a SHA-256 of the query, so candidate names never appear in file
names. The cache holds the raw response (internal use only, never committed).
Network access happens only when the caller passes online=True.
"""
from __future__ import annotations

import hashlib
import json
import os
import pathlib
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _cache  # noqa: E402

REPO = pathlib.Path(__file__).resolve().parent.parent
CACHE = _cache.cache_dir("duggan-names")
KEY_FILE = pathlib.Path.home() / ".config" / "unify-graph" / "duggan.env"
API_URL = "https://analytics.dugganusa.com/api/v1/search"
UA = "unify-graph/1.0 (candidate corroboration)"
RATE_LIMIT = 2.0    # seconds between requests
LIMIT = 25          # hits requested per query


class QuotaExhausted(Exception):
    pass


def api_key() -> str | None:
    k = os.environ.get("DUGGAN_API_KEY", "").strip()
    if k:
        return k
    if KEY_FILE.exists():
        for ln in KEY_FILE.read_text().splitlines():
            if ln.strip().startswith("DUGGAN_API_KEY="):
                return ln.split("=", 1)[1].strip().strip('"\'') or None
    return None


def _cache_path(query: str) -> pathlib.Path:
    return CACHE / (hashlib.sha256(query.encode()).hexdigest()[:32] + ".json")


class Client:
    def __init__(self, online: bool = False):
        self.key = api_key()
        self.online = online and self.key is not None
        self._last = 0.0
        self.stats = {"cached": 0, "fetched": 0, "uncached_skipped": 0, "errors": 0}
        self.exhausted = False

    def search(self, query: str) -> dict | None:
        """Raw response for `query`, from cache or (if online) the API."""
        p = _cache_path(query)
        if p.exists():
            self.stats["cached"] += 1
            return json.loads(p.read_text())
        if not self.online or self.exhausted:
            self.stats["uncached_skipped"] += 1
            return None
        wait = RATE_LIMIT - (time.monotonic() - self._last)
        if wait > 0:
            time.sleep(wait)
        url = API_URL + "?" + urllib.parse.urlencode(
            {"q": query, "indexes": "epstein_files", "limit": str(LIMIT)})
        req = urllib.request.Request(url, headers={
            "User-Agent": UA, "Authorization": f"Bearer {self.key}"})
        try:
            with urllib.request.urlopen(req, timeout=20) as r:
                data = json.loads(r.read())
        except urllib.error.HTTPError as e:
            self._last = time.monotonic()
            if e.code == 429:
                self.exhausted = True
                self.stats["uncached_skipped"] += 1
                return None
            self.stats["errors"] += 1
            return None
        except Exception:
            self._last = time.monotonic()
            self.stats["errors"] += 1
            return None
        self._last = time.monotonic()
        if not isinstance(data, dict) or not data.get("success", True):
            self.stats["errors"] += 1
            return None
        CACHE.mkdir(parents=True, exist_ok=True)
        p.write_text(json.dumps({"query": query, "response": data}, sort_keys=True))
        self.stats["fetched"] += 1
        return {"query": query, "response": data}


def hits(cached: dict | None) -> list[dict]:
    """[{efta_id, people, text}] from a cached response; text is internal."""
    if not cached:
        return []
    data = (cached.get("response") or {}).get("data") or {}
    out = []
    for h in data.get("hits") or []:
        if not isinstance(h, dict):
            continue
        efta = str(h.get("efta_id") or "").strip()
        if not efta:
            continue
        people = [str(x) for x in (h.get("people") or []) if isinstance(x, (str, int))]
        text = str(h.get("content_preview") or h.get("content") or "")
        out.append({"efta_id": efta, "people": people, "text": text})
    return out
