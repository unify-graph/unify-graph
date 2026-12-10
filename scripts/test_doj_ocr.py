#!/usr/bin/env python3
"""Tests for the DOJ OCR corroboration source (ADR-013, SRC-023).

Synthetic data only: the parquet files are written here by a minimal
writer, and every name is made up. Run: cd scripts && python3 -m unittest test_doj_ocr
"""
from __future__ import annotations

import hashlib
import json
import pathlib
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _doj_ocr  # noqa: E402
import _parquet  # noqa: E402


# ── a minimal parquet writer (Thrift compact protocol) ───────────

def _varint(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def _zz(n):
    return (n << 1) ^ (n >> 63)


class _T:
    """Thrift compact values: (type, value)."""
    @staticmethod
    def i32(v): return (5, v)
    @staticmethod
    def i64(v): return (6, v)
    @staticmethod
    def bin(v): return (8, v.encode() if isinstance(v, str) else v)
    @staticmethod
    def lst(et, items): return (9, (et, items))
    @staticmethod
    def st(fields): return (12, fields)


def _enc_val(t, v):
    if t in (5, 6):
        return _varint(_zz(v))
    if t == 8:
        return _varint(len(v)) + v
    if t == 9:
        et, items = v
        head = bytes([(len(items) << 4) | et]) if len(items) < 15 else bytes([0xF0 | et]) + _varint(len(items))
        return head + b"".join(_enc_val(et, i[1] if isinstance(i, tuple) else i) for i in items)
    if t == 12:
        return _enc_struct(v)
    raise ValueError(t)


def _enc_struct(fields):
    out, last = bytearray(), 0
    for fid in sorted(fields):
        t, v = fields[fid]
        if t == "bool":
            t, v = (1 if v else 2), None
        delta = fid - last
        out.append((delta << 4) | t if 0 < delta < 16 else t)
        if not 0 < delta < 16:
            out += _varint(_zz(fid))
        if v is not None:
            out += _enc_val(t, v)
        last = fid
    out.append(0)
    return bytes(out)


def _rle_bits1(bits):
    """RLE/bit-packed hybrid, bit width 1, as one bit-packed run."""
    groups = (len(bits) + 7) // 8
    packed = bytearray(groups)
    for i, b in enumerate(bits):
        if b:
            packed[i // 8] |= 1 << (i % 8)
    return _varint((groups << 1) | 1) + bytes(packed)


def write_parquet(path, columns, rows, dict_columns=(), codec=0, v2_columns=()):
    """columns: [(name, 'str'|'bool')]; rows: list of tuples (None = null).
    Columns in dict_columns use a dictionary page + RLE_DICTIONARY indices;
    columns in v2_columns use DATA_PAGE_V2. codec 0 = uncompressed, 6 = zstd (CLI)."""
    def compress(b):
        if codec == 0:
            return b
        return subprocess.run(["zstd", "-q", "-c"], input=b, capture_output=True, check=True).stdout

    body = bytearray(b"PAR1")
    chunks = []
    for ci, (name, kind) in enumerate(columns):
        vals = [r[ci] for r in rows]
        defs = [0 if v is None else 1 for v in vals]
        present = [v for v in vals if v is not None]
        start = len(body)
        dict_off = None
        if kind == "bool":
            bits = bytearray((len(present) + 7) // 8)
            for i, v in enumerate(present):
                if v:
                    bits[i // 8] |= 1 << (i % 8)
            values, enc = bytes(bits), 0
        elif name in dict_columns:
            uniq = sorted(set(present))
            dpage = b"".join(struct.pack("<I", len(u.encode())) + u.encode() for u in uniq)
            cd = compress(dpage)
            hdr = _enc_struct({1: _T.i32(2), 2: _T.i32(len(dpage)), 3: _T.i32(len(cd)),
                               7: _T.st({1: _T.i32(len(uniq)), 2: _T.i32(0)})})
            dict_off = len(body)
            body += hdr + cd
            idx = [uniq.index(v) for v in present]
            width = max(1, (len(uniq) - 1).bit_length())
            # one bit-packed run
            groups = (len(idx) + 7) // 8
            acc, nbits, packed = 0, 0, bytearray()
            for v in idx + [0] * (groups * 8 - len(idx)):
                acc |= v << nbits
                nbits += width
                while nbits >= 8:
                    packed.append(acc & 0xFF)
                    acc >>= 8
                    nbits -= 8
            values, enc = bytes([width]) + _varint((groups << 1) | 1) + bytes(packed), 8
        else:
            values = b"".join(struct.pack("<I", len(v.encode())) + v.encode() for v in present)
            enc = 0
        levels = _rle_bits1(defs)
        data_off = len(body)
        if name in v2_columns:
            cv = compress(values)
            hdr = _enc_struct({1: _T.i32(3), 2: _T.i32(len(levels) + len(values)),
                               3: _T.i32(len(levels) + len(cv)),
                               8: _T.st({1: _T.i32(len(vals)), 2: _T.i32(len(vals) - len(present)),
                                         3: _T.i32(len(vals)), 4: _T.i32(enc),
                                         5: _T.i32(len(levels)), 6: _T.i32(0)})})
            body += hdr + levels + cv
        else:
            page = struct.pack("<I", len(levels)) + levels + values
            cp = compress(page)
            hdr = _enc_struct({1: _T.i32(0), 2: _T.i32(len(page)), 3: _T.i32(len(cp)),
                               5: _T.st({1: _T.i32(len(vals)), 2: _T.i32(enc),
                                         3: _T.i32(3), 4: _T.i32(3)})})
            body += hdr + cp
        md = {1: _T.i32(0 if kind == "bool" else 6), 2: _T.lst(5, [enc]),
              3: _T.lst(8, [name.encode()]), 4: _T.i32(codec), 5: _T.i64(len(vals)),
              6: _T.i64(len(body) - start), 7: _T.i64(len(body) - start), 9: _T.i64(data_off)}
        if dict_off is not None:
            md[11] = _T.i64(dict_off)
        chunks.append(_T.st({2: _T.i64(start), 3: _T.st(md)}))
    schema = [_T.st({4: _T.bin("schema"), 5: _T.i32(len(columns))})]
    for name, kind in columns:
        schema.append(_T.st({1: _T.i32(0 if kind == "bool" else 6), 3: _T.i32(1), 4: _T.bin(name)}))
    meta = _enc_struct({1: _T.i32(1), 2: _T.lst(12, schema), 3: _T.i64(len(rows)),
                        4: _T.lst(12, [_T.st({1: _T.lst(12, chunks), 2: _T.i64(0),
                                              3: _T.i64(len(rows))})])})
    body += meta + struct.pack("<I", len(meta)) + b"PAR1"
    pathlib.Path(path).write_bytes(bytes(body))


COLS = [("file_key", "str"), ("full_text", "str"), ("ocr_source", "str"), ("is_photo", "bool")]


class ParquetReaderTest(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)

    ROWS = [("EFTA00000002", "Alpha text", None, False),
            ("EFTA00000001", None, "tesseract-community", None),
            ("EFTA00000003", "Gamma ünïcode", None, True)]

    def test_reads_plain_optional_columns_with_nulls(self):
        p = self.tmp / "a.parquet"
        write_parquet(p, COLS, self.ROWS)
        self.assertEqual(list(_parquet.iter_rows(p, ["file_key", "full_text", "ocr_source", "is_photo"])),
                         self.ROWS)

    def test_reads_only_requested_columns_in_requested_order(self):
        p = self.tmp / "a.parquet"
        write_parquet(p, COLS, self.ROWS)
        self.assertEqual(list(_parquet.iter_rows(p, ["is_photo", "file_key"])),
                         [(False, "EFTA00000002"), (None, "EFTA00000001"), (True, "EFTA00000003")])

    def test_reads_dictionary_and_v2_pages(self):
        p = self.tmp / "a.parquet"
        write_parquet(p, COLS, self.ROWS, dict_columns=("ocr_source", "file_key"), v2_columns=("full_text",))
        self.assertEqual(list(_parquet.iter_rows(p, ["file_key", "full_text", "ocr_source", "is_photo"])),
                         self.ROWS)

    @unittest.skipUnless(shutil.which("zstd"), "zstd CLI not installed")
    def test_reads_zstd_pages(self):
        p = self.tmp / "a.parquet"
        write_parquet(p, COLS, self.ROWS, dict_columns=("ocr_source",), v2_columns=("full_text",), codec=6)
        self.assertEqual(list(_parquet.iter_rows(p, ["file_key", "full_text", "ocr_source", "is_photo"])),
                         self.ROWS)

    def test_unknown_column_is_an_error(self):
        p = self.tmp / "a.parquet"
        write_parquet(p, COLS, self.ROWS)
        with self.assertRaises(KeyError):
            list(_parquet.iter_rows(p, ["no_such_column"]))


class CacheVerifyTest(unittest.TestCase):
    """The sweep must refuse a cache that does not match the pins (ADR-013)."""

    def setUp(self):
        self.cache = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.cache)
        self.pins = {}
        for rel, data in (("LICENSE", b"licence"), ("data/documents/d-0.parquet", b"one"),
                          ("data/documents/d-1.parquet", b"two")):
            p = self.cache / rel
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(data)
            self.pins[rel] = hashlib.sha256(data).hexdigest()
        self.write_manifest(dict(self.pins))

    def write_manifest(self, shas, revision=_doj_ocr.REVISION):
        (self.cache / _doj_ocr.MANIFEST).write_text(json.dumps({
            "revision": revision,
            "files": {k: {"sha256": v, "url": _doj_ocr.url_for(k)} for k, v in shas.items()}}))

    def test_matching_cache_returns_the_parquet_files(self):
        got = _doj_ocr.verify_cache(self.cache, pins=self.pins)
        self.assertEqual([p.name for p in got], ["d-0.parquet", "d-1.parquet"])

    def test_missing_manifest_is_refused(self):
        (self.cache / _doj_ocr.MANIFEST).unlink()
        with self.assertRaisesRegex(_doj_ocr.CacheError, "doj_ocr_fetch"):
            _doj_ocr.verify_cache(self.cache, pins=self.pins)

    def test_manifest_sha_differing_from_pin_is_refused(self):
        shas = dict(self.pins)
        shas["data/documents/d-1.parquet"] = "0" * 64
        self.write_manifest(shas)
        with self.assertRaisesRegex(_doj_ocr.CacheError, "d-1.parquet"):
            _doj_ocr.verify_cache(self.cache, pins=self.pins)

    def test_file_changed_on_disk_is_refused(self):
        (self.cache / "data/documents/d-0.parquet").write_bytes(b"tampered")
        with self.assertRaisesRegex(_doj_ocr.CacheError, "d-0.parquet"):
            _doj_ocr.verify_cache(self.cache, pins=self.pins)

    def test_other_revision_is_refused(self):
        self.write_manifest(dict(self.pins), revision="f" * 40)
        with self.assertRaisesRegex(_doj_ocr.CacheError, "revision"):
            _doj_ocr.verify_cache(self.cache, pins=self.pins)

    def test_recovered_redactions_paths_are_refused(self):
        with self.assertRaises(ValueError):
            _doj_ocr.url_for("data/recovered_redactions/recovered_redactions-00000-of-00001.parquet")

    def test_pins_hold_only_documents_licence_and_provenance(self):
        for rel in _doj_ocr.PINS:
            self.assertNotIn("recovered_redactions", rel)
            self.assertTrue(rel in ("LICENSE", "PROVENANCE.md") or rel.startswith("data/documents/"), rel)
        self.assertEqual(sum(r.endswith(".parquet") for r in _doj_ocr.PINS), 15)
