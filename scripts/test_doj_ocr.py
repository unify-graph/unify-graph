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
import _match  # noqa: E402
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


def write_parquet(path, columns, rows, dict_columns=(), codec=0, v2_columns=(), required=()):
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
        schema.append(_T.st({1: _T.i32(0 if kind == "bool" else 6),
                             3: _T.i32(0 if name in required else 1), 4: _T.bin(name)}))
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

    def test_required_columns_are_refused_not_misread(self):
        # REQUIRED columns carry no definition levels; this reader handles OPTIONAL only.
        p = self.tmp / "a.parquet"
        write_parquet(p, COLS, self.ROWS, required=("file_key",))
        with self.assertRaises(NotImplementedError):
            list(_parquet.iter_rows(p, ["file_key"]))

    def test_unknown_column_is_an_error(self):
        p = self.tmp / "a.parquet"
        write_parquet(p, COLS, self.ROWS)
        with self.assertRaises(KeyError):
            list(_parquet.iter_rows(p, ["no_such_column"]))


def toks(*names):
    return [n.split() for n in names]


class ScanRowsTest(unittest.TestCase):
    """Full-name search over corpus rows (ADR-011 matching, ADR-013 row filter)."""

    def scan(self, rows, names):
        return _doj_ocr.scan_rows(rows, names)

    def test_full_name_hit_records_the_smallest_efta(self):
        rows = [("EFTA00000009", "Met Jane Roe today.", None, False),
                ("EFTA00000004", "Cc: JANE ROE", None, False),
                ("EFTA00000001", "Nothing here", None, False)]
        self.assertEqual(self.scan(rows, {"k": toks("jane roe")}).hits, {"k": "EFTA00000004"})

    def test_surname_alone_is_not_a_hit(self):
        rows = [("EFTA00000001", "Ms. Roe said Jane left", None, False)]
        self.assertEqual(self.scan(rows, {"k": toks("jane roe")}).hits, {})

    def test_any_full_name_alias_counts(self):
        rows = [("EFTA00000002", "signed Janet Q. Roe-Smith", None, False)]
        self.assertEqual(self.scan(rows, {"k": toks("jane roe", "janet q roe smith")}).hits,
                         {"k": "EFTA00000002"})

    def test_name_followed_by_generational_suffix_is_a_different_person(self):
        rows = [("EFTA00000001", "John Public Jr. arrived", None, False),
                ("EFTA00000005", "John Public, Jr. arrived", None, False)]
        got = self.scan(rows, {"senior": toks("john public"), "junior": toks("john public jr")})
        self.assertEqual(got.hits, {"junior": "EFTA00000001"})

    def test_normalisation_matches_the_held_document_sources(self):
        rows = [("EFTA00000003", "lunch with JOSÉ\nRoe's driver", None, False)]
        self.assertEqual(self.scan(rows, {"k": toks("jose roe")}).hits, {"k": "EFTA00000003"})

    def test_rhowardstone_tesseract_rows_are_leads_not_hits(self):
        rows = [("EFTA00000001", "Jane Roe", "tesseract-community", False),
                ("EFTA00000002", "Jane Roe", "gemini-3.8-flash", False),
                ("EFTA00000003", "Mary Poe", "tesseract-community", False)]
        got = self.scan(rows, {"a": toks("jane roe"), "b": toks("mary poe")})
        self.assertEqual(got.hits, {"a": "EFTA00000002"})
        self.assertEqual(got.lead_hits, {"a": "EFTA00000001", "b": "EFTA00000003"})

    def test_unknown_ocr_sources_are_skipped_not_counted(self):
        # ADR-013 allows kabasshouse's own OCR only: null, gemini-* or olmocr.
        rows = [("EFTA00000001", "Jane Roe", "someone-else-ocr", False),
                ("EFTA00000002", "Jane Roe", "olmocr", False),
                ("EFTA00000003", "Jane Roe", "gemini-2.5-flash-lite;gemini-3.8-flash", False)]
        got = self.scan(rows, {"k": toks("jane roe")})
        self.assertEqual(got.hits, {"k": "EFTA00000002"})
        self.assertEqual(got.stats["rows_unknown_ocr"], 1)

    def test_photo_rows_and_non_efta_keys_are_ignored(self):
        rows = [("EFTA00000001", "Photo of Jane Roe", None, True),
                ("DOJ-OGR-00000001", "Jane Roe", None, False),
                (None, "Jane Roe", None, False),
                ("EFTA00000002", None, None, False)]
        got = self.scan(rows, {"k": toks("jane roe")})
        self.assertEqual((got.hits, got.lead_hits), ({}, {}))
        self.assertEqual(got.stats["rows_photo"], 1)
        self.assertEqual(got.stats["rows_not_efta"], 2)


class DocTokensTest(unittest.TestCase):
    """_match.doc_tokens strips transcript line numbers exactly as the original
    regex did, but in linear time (OCR text has long whitespace runs)."""

    CASES = ["Q. Did you see Jane Roe?  12", "Jane Roe 7", "line 123", "12", "  12", "x\t5 \t",
             "Roe 1a", "page 3 of 4", "", "   ", "a ١٢", "no number here", "Jane   99   "]

    def test_line_number_stripping_matches_the_regex(self):
        import re
        rx = re.compile(r"\s+\d{1,2}\s*$")
        for ln in self.CASES:
            self.assertEqual(_match._strip_line_no(ln), rx.sub("", ln), repr(ln))

    def test_long_whitespace_runs_are_fast(self):
        import time
        t0 = time.monotonic()
        _match.doc_tokens(" " * 200_000 + "Jane Roe")
        self.assertLess(time.monotonic() - t0, 1.0)


class ScanFilesTest(unittest.TestCase):
    def test_parallel_scan_over_parquet_files_merges_minimums(self):
        tmp = pathlib.Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, tmp)
        write_parquet(tmp / "a.parquet", COLS, [("EFTA00000007", "Jane Roe", None, False),
                                                 ("EFTA00000008", "Mary Poe", None, False)])
        write_parquet(tmp / "b.parquet", COLS, [("EFTA00000003", "jane roe", None, False),
                                                 ("EFTA00000001", "Mary Poe", "tesseract-community", False)])
        got = _doj_ocr.scan([tmp / "a.parquet", tmp / "b.parquet"],
                            {"a": toks("jane roe"), "b": toks("mary poe")}, workers=2)
        self.assertEqual(got.hits, {"a": "EFTA00000003", "b": "EFTA00000008"})
        self.assertEqual(got.lead_hits, {"b": "EFTA00000001"})
        self.assertEqual(got.stats["rows"], 4)


class SweepCorroborationTest(unittest.TestCase):
    """candidate_sweep: which candidates are searched, and what is recorded."""

    def setUp(self):
        import candidate_sweep
        self.cs = candidate_sweep

    def group(self, name, protected=None, **extra):
        return {"key": self.cs.key_of(name), "name": name, "names": [name], "protected": protected,
                "extractions": dict(extra), "leads": {}}

    def test_targets_are_pending_unprotected_candidates_with_usable_names(self):
        groups = {g["key"]: g for g in (
            self.group("Jane Roe", epstein_exposed="jane-roe"),
            self.group("Mary Poe"),                                   # rhowardstone-only: searched
            self.group("Ann Doe", protected="victim_not_self_identified"),
            self.group("Bob Rejected", epstein_exposed="bob"),
            self.group("Carl Hashed"),
        )}
        existing = {"bob_rejected": {"status": "rejected"},
                    "sha256:h": {"status": "pending"}}
        got = self.cs.doj_ocr_targets(groups, existing, {"carl_hashed": "sha256:h"})
        self.assertEqual(sorted(got), ["carl_hashed", "jane_roe", "mary_poe"])
        self.assertEqual(got["jane_roe"], [["jane", "roe"]])

    def test_hits_become_the_doc_doj_ocr_extraction(self):
        groups = {"jane_roe": self.group("Jane Roe", epstein_exposed="jane-roe"),
                  "mary_poe": self.group("Mary Poe")}
        res = _doj_ocr.ScanResult(hits={"jane_roe": "EFTA00000004"},
                                  lead_hits={"mary_poe": "EFTA00000001", "jane_roe": "EFTA00000002"})
        stats = self.cs.Stats()
        self.cs.corroborate_doj_ocr(groups, res, stats)
        self.assertEqual(groups["jane_roe"]["extractions"],
                         {"epstein_exposed": "jane-roe", "doc:doj_ocr": "EFTA00000004"})
        self.assertEqual(groups["mary_poe"]["extractions"], {})
        self.assertEqual(stats["extraction.doc:doj_ocr"], 1)
        self.assertEqual(stats["doj_ocr_lead_only"], 1)

    def test_a_sweep_without_the_corpus_keeps_earlier_doj_ocr_values(self):
        # A default run (no --doj-ocr) must not erase corroboration found earlier.
        groups = {"jane_roe": self.group("Jane Roe", epstein_exposed="jane-roe"),
                  "carl_hashed": self.group("Carl Hashed"),
                  "ann_doe": self.group("Ann Doe", protected="minor")}
        existing = {"jane_roe": {"status": "pending", "extractions": {"doc:doj_ocr": "EFTA00000004"}},
                    "sha256:h": {"status": "pending", "extractions": {"doc:doj_ocr": "sha256:x"}}}
        local = {"hashed": {"sha256:h": {"key": "carl_hashed",
                                         "extractions": {"doc:doj_ocr": "EFTA00000009"}}},
                 "protected": {}}
        stats = self.cs.Stats()
        self.cs.carry_doj_ocr(groups, existing, local, {"carl_hashed": "sha256:h"}, stats)
        self.assertEqual(groups["jane_roe"]["extractions"]["doc:doj_ocr"], "EFTA00000004")
        self.assertEqual(groups["carl_hashed"]["extractions"]["doc:doj_ocr"], "EFTA00000009")
        self.assertNotIn("doc:doj_ocr", groups["ann_doe"]["extractions"])
        self.assertEqual(stats["doj_ocr_carried"], 2)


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
