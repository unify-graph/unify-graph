#!/usr/bin/env python3
"""Minimal stdlib Parquet reader for flat files of OPTIONAL columns.

Enough for the kabasshouse documents layer (ADR-013): BYTE_ARRAY (strings) and
BOOLEAN columns, flat schema, max definition level 1, DATA_PAGE and
DATA_PAGE_V2, PLAIN and (RLE_)DICTIONARY encodings, codecs UNCOMPRESSED and
ZSTD. ZSTD is decompressed by the `zstd` command-line tool, one call per column
chunk, because Python 3.12 has no zstd module. Anything else raises
NotImplementedError rather than guessing.

Input files are untrusted data: they are only parsed, never executed.
"""
from __future__ import annotations

import shutil
import struct
import subprocess
from typing import Iterator, List, Sequence

PAR1 = b"PAR1"

# Thrift compact protocol ─────────────────────────────────────────


def _varint(b, i):
    r = s = 0
    while True:
        c = b[i]
        i += 1
        r |= (c & 0x7F) << s
        s += 7
        if c < 0x80:
            return r, i


def _zz(n):
    return (n >> 1) ^ -(n & 1)


def _value(b, i, t):
    if t in (1, 2):
        return t == 1, i
    if t == 3:
        return b[i], i + 1
    if t in (4, 5, 6):
        v, i = _varint(b, i)
        return _zz(v), i
    if t == 7:
        return struct.unpack_from("<d", b, i)[0], i + 8
    if t == 8:
        n, i = _varint(b, i)
        return bytes(b[i:i + n]), i + n
    if t in (9, 10):
        h = b[i]
        i += 1
        n, et = h >> 4, h & 15
        if n == 15:
            n, i = _varint(b, i)
        out = []
        for _ in range(n):
            if et in (1, 2):
                out.append(b[i] == 1)
                i += 1
            else:
                v, i = _value(b, i, et)
                out.append(v)
        return out, i
    if t == 11:
        h, i = _varint(b, i)
        if h == 0:
            return {}, i
        kt_vt = b[i]
        i += 1
        out = {}
        for _ in range(h):
            k, i = _value(b, i, kt_vt >> 4)
            v, i = _value(b, i, kt_vt & 15)
            out[k] = v
        return out, i
    if t == 12:
        return _struct(b, i)
    raise ValueError(f"thrift type {t}")


def _struct(b, i):
    """A Thrift struct as {field id: value}."""
    d, fid = {}, 0
    while True:
        h = b[i]
        i += 1
        if h == 0:
            return d, i
        delta, t = h >> 4, h & 15
        if delta:
            fid += delta
        else:
            v, i = _varint(b, i)
            fid = _zz(v)
        d[fid], i = _value(b, i, t)


# Encodings ──────────────────────────────────────────────────────

def _hybrid(b, i, end, width, count):
    """RLE / bit-packed hybrid: `count` values of `width` bits from b[i:end]."""
    out: List[int] = []
    nbytes = (width + 7) // 8
    mask = (1 << width) - 1
    while len(out) < count and i < end:
        h, i = _varint(b, i)
        if h & 1:
            groups = h >> 1
            n = groups * width
            chunk = int.from_bytes(b[i:i + n], "little")
            i += n
            out.extend((chunk >> (k * width)) & mask for k in range(groups * 8))
        else:
            v = int.from_bytes(b[i:i + nbytes], "little")
            i += nbytes
            out.extend([v] * (h >> 1))
    if len(out) < count:
        raise ValueError("truncated RLE/bit-packed run")
    return out[:count]


def _plain_bytes(b, i, n):
    out = []
    for _ in range(n):
        ln = struct.unpack_from("<I", b, i)[0]
        i += 4
        out.append(bytes(b[i:i + ln]))
        i += ln
    return out


def _plain_bools(b, i, n):
    return [bool((b[i + k // 8] >> (k % 8)) & 1) for k in range(n)]


# Decompression ──────────────────────────────────────────────────

def _zstd_many(frames: Sequence[bytes], sizes: Sequence[int]) -> List[bytes]:
    """Decompress concatenated zstd frames in one CLI call, split by known sizes."""
    if not frames:
        return []
    exe = shutil.which("zstd")
    if exe is None:
        raise RuntimeError("the parquet files are zstd-compressed and the `zstd` command is not "
                           "installed (e.g. apt install zstd, brew install zstd)")
    out = subprocess.run([exe, "-d", "-q", "-c"], input=b"".join(frames),
                         capture_output=True, check=True).stdout
    if len(out) != sum(sizes):
        raise ValueError(f"zstd output {len(out)} bytes, expected {sum(sizes)}")
    res, at = [], 0
    for s in sizes:
        res.append(out[at:at + s])
        at += s
    return res


def _decompress(codec, frames, sizes):
    if codec == 0:
        return list(frames)
    if codec == 6:
        nonempty = [(k, f) for k, f in enumerate(frames) if sizes[k]]
        dec = _zstd_many([f for _, f in nonempty], [sizes[k] for k, _ in nonempty])
        out = [b""] * len(frames)
        for (k, _), d in zip(nonempty, dec):
            out[k] = d
        return out
    raise NotImplementedError(f"parquet codec {codec}")


# Reading ────────────────────────────────────────────────────────

def read_metadata(path):
    with open(path, "rb") as f:
        f.seek(0, 2)
        size = f.tell()
        f.seek(size - 8)
        tail = f.read(8)
        if tail[4:] != PAR1:
            raise ValueError(f"{path}: not a parquet file")
        n = struct.unpack("<I", tail[:4])[0]
        f.seek(size - 8 - n)
        meta, _ = _struct(f.read(n), 0)
    return meta


def _column_chunk(f, cmd, ptype):
    """Values (None for null) of one column chunk."""
    codec = cmd[4]
    start = cmd.get(11) or cmd[9]
    if cmd.get(11) is not None and cmd[9] < cmd[11]:
        start = cmd[9]
    f.seek(start)
    raw = f.read(cmd[7])
    pages, i = [], 0
    while i < len(raw):
        hdr, i = _struct(raw, i)
        body = raw[i:i + hdr[3]]
        i += hdr[3]
        pages.append((hdr, body))
    frames, sizes, plan = [], [], []
    for hdr, body in pages:
        kind = hdr[1]
        if kind in (0, 2):
            frames.append(body)
            sizes.append(hdr[2])
            plan.append((hdr, b"", len(frames) - 1))
        elif kind == 3:
            v2 = hdr[8]
            lv = v2.get(5, 0) + v2.get(6, 0)
            if v2.get(7, True):
                frames.append(body[lv:])
                sizes.append(hdr[2] - lv)
                plan.append((hdr, body[:lv], len(frames) - 1))
            else:
                plan.append((hdr, body, None))
        # index pages (1) are skipped
    dec = _decompress(codec, frames, sizes)

    dictionary = None
    out: list = []
    for hdr, levels, k in plan:
        kind = hdr[1]
        data = dec[k] if k is not None else b""
        if kind == 2:
            n = hdr[7][1]
            dictionary = (_plain_bools(data, 0, n) if ptype == 0 else _plain_bytes(data, 0, n))
            continue
        if kind == 0:
            dph = hdr[5]
            n, enc = dph[1], dph[2]
            ln = struct.unpack_from("<I", data, 0)[0]
            defs = _hybrid(data, 4, 4 + ln, 1, n)
            vals, vi = data, 4 + ln
        else:
            v2 = hdr[8]
            n, enc = v2[1], v2[4]
            if v2.get(6, 0):
                raise NotImplementedError("repeated columns")
            dl = v2.get(5, 0)
            defs = _hybrid(levels, 0, dl, 1, n) if dl else [1] * n
            if k is None:
                vals, vi = levels, dl
            else:
                vals, vi = data, 0
        present = sum(defs)
        if enc in (2, 8):
            if dictionary is None:
                raise ValueError("dictionary-encoded page without a dictionary page")
            width = vals[vi]
            idx = _hybrid(vals, vi + 1, len(vals), width, present) if width else [0] * present
            got = [dictionary[x] for x in idx]
        elif enc == 0:
            got = _plain_bools(vals, vi, present) if ptype == 0 else _plain_bytes(vals, vi, present)
        elif enc == 3 and ptype == 0:
            ln = struct.unpack_from("<I", vals, vi)[0]
            got = [bool(x) for x in _hybrid(vals, vi + 4, vi + 4 + ln, 1, present)]
        else:
            raise NotImplementedError(f"parquet encoding {enc} for type {ptype}")
        it = iter(got)
        out.extend(next(it) if d else None for d in defs)
    return out


def iter_rows(path, columns: Sequence[str]) -> Iterator[tuple]:
    """Rows of the named columns, in the order given. Strings are decoded as
    UTF-8 (invalid bytes replaced); booleans are bool; nulls are None."""
    meta = read_metadata(path)
    schema = {e[4].decode(): e for e in meta[2][1:]}
    for c in columns:
        if c not in schema:
            raise KeyError(f"{path}: no column {c!r}")
        if schema[c].get(3, 0) != 1:   # 0 required (no def levels), 2 repeated
            raise NotImplementedError(f"column {c!r} is not OPTIONAL")
        if schema[c].get(1) not in (0, 6):
            raise NotImplementedError(f"column {c!r} has physical type {schema[c].get(1)}")
    with open(path, "rb") as f:
        for rg in meta[4]:
            by_name = {b".".join(cc[3][3]).decode(): cc[3] for cc in rg[1]}
            cols = []
            for c in columns:
                ptype = schema[c][1]
                vals = _column_chunk(f, by_name[c], ptype)
                if ptype == 6:
                    vals = [None if v is None else v.decode("utf-8", "replace") for v in vals]
                if len(vals) != rg[3]:
                    raise ValueError(f"{path}: column {c!r} has {len(vals)} values, "
                                     f"row group has {rg[3]} rows")
                cols.append(vals)
            yield from zip(*cols)
