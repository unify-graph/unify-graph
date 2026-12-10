"""IRS Form 990 e-file data (SRC-025, ticket 67): fetch and parse.

The IRS publishes e-filed 990-series returns as XML, one file per return, in
yearly index CSVs plus monthly ZIP batches of 0.2-2.6 GB
(https://www.irs.gov/charities-non-profits/form-990-series-downloads). This
module reads only the members it needs: an HTTP Range reader makes the remote
ZIP seekable, so zipfile reads its central directory and one member without
downloading the batch.

Cache layout under $UNIFY_CACHE_DIR/irs990/ (mode 700 dirs, 600 files):

    downloads.html          the IRS downloads page (ZIP URLs per index year)
    index/index_YYYY.csv    the IRS yearly index
    listings/<zip>.json     member names of a batch ZIP
    xml/<OBJECT_ID>_public.xml
    eo-bmf/eoN.csv          the EO Business Master File extract, by region
    filings.json            written by irs990_sweep.py: registered document ID
                            -> {object_id, ein, tax_period, form}; read by
                            candidate_sweep.py for the 990-named people

Stdlib only. Parsing returns figures, grants and people; callers decide what
may be committed (people never are: they go to the candidate pipeline).
"""
from __future__ import annotations

import csv
import io
import json
import os
import pathlib
import re
import sys
import urllib.request
import xml.etree.ElementTree as ET
import zipfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import _cache  # noqa: E402

DOWNLOADS_PAGE = "https://www.irs.gov/charities-non-profits/form-990-series-downloads"
XML_BASE = "https://apps.irs.gov/pub/epostcard/990/xml"
INDEX_URL = XML_BASE + "/{year}/index_{year}.csv"
EO_BMF_URL = "https://www.irs.gov/pub/irs-soi/eo{region}.csv"
EO_BMF_REGIONS = (1, 2, 3, 4)
FIRST_INDEX_YEAR = 2019   # the earliest year the downloads page lists
UA = "unify-graph/1.0 (IRS 990 public records; research)"

# Return types whose figures, grants and people we read. 990-T (unrelated
# business income) is a different return and is skipped.
FORMS = {"990": "990", "990PF": "990-PF", "990EZ": "990-EZ"}

ZIP_RE = re.compile(r'href="(https://apps\.irs\.gov/pub/epostcard/990/xml/(\d{4})/[^"]+\.zip)"')


# ── cache ────────────────────────────────────────────────────────

def cache_root(base=None) -> pathlib.Path:
    return _cache.cache_dir("irs990", base=base)


def private_write(path: pathlib.Path, data: bytes):
    """Write a cache file, mode 600, its directories mode 700."""
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    for d in (path.parent, path.parent.parent):
        if d.name and d.exists():
            try:
                os.chmod(d, 0o700)
            except OSError:
                pass
    tmp = path.with_name(path.name + ".part")
    tmp.write_bytes(data)
    os.chmod(tmp, 0o600)
    tmp.replace(path)


class Offline(Exception):
    """A needed file is not cached and the network is off."""


# ── HTTP ─────────────────────────────────────────────────────────

def _default_open(req):
    return urllib.request.urlopen(req, timeout=120)


class RangeFile(io.RawIOBase):
    """A read-only, seekable view of a remote file through HTTP Range requests.
    Wrap in io.BufferedReader; zipfile needs only seek/tell/read."""

    def __init__(self, url, opener=_default_open):
        self.url, self.opener, self.pos = url, opener, 0
        req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": UA})
        with opener(req) as r:
            self.size = int(r.headers["Content-Length"])
        self.requests = 0

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, off, whence=io.SEEK_SET):
        self.pos = {io.SEEK_SET: off, io.SEEK_CUR: self.pos + off,
                    io.SEEK_END: self.size + off}[whence]
        return self.pos

    def readinto(self, b):
        if self.pos >= self.size:
            return 0
        end = min(self.pos + len(b), self.size) - 1
        req = urllib.request.Request(self.url, headers={
            "User-Agent": UA, "Range": f"bytes={self.pos}-{end}"})
        with self.opener(req) as r:
            if getattr(r, "status", 206) != 206:
                raise OSError(f"server ignored Range for {self.url}")
            data = r.read()
        self.requests += 1
        n = len(data)
        b[:n] = data
        self.pos += n
        return n


def open_remote_zip(url, opener=_default_open) -> zipfile.ZipFile:
    return zipfile.ZipFile(io.BufferedReader(RangeFile(url, opener), buffer_size=1 << 20))


def fetch(url, opener=_default_open) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with opener(req) as r:
        return r.read()


# ── index and batches ────────────────────────────────────────────

def cached_or_fetch(path, url, offline, opener=_default_open) -> pathlib.Path:
    if not path.exists():
        if offline:
            raise Offline(str(path.name))
        private_write(path, fetch(url, opener))
    return path


def zip_urls(root, offline, opener=_default_open) -> dict:
    """{index year: [batch ZIP URLs]} from the cached downloads page."""
    page = cached_or_fetch(root / "downloads.html", DOWNLOADS_PAGE, offline, opener)
    out = {}
    for url, year in ZIP_RE.findall(page.read_text(errors="replace")):
        out.setdefault(int(year), [])
        if url not in out[int(year)]:
            out[int(year)].append(url)
    return out


def index_rows(root, years, eins, offline, opener=_default_open):
    """Index rows (dicts, upper-case keys plus INDEX_YEAR) for the given EINs."""
    eins = {e.zfill(9) for e in eins}
    for year in years:
        path = cached_or_fetch(root / "index" / f"index_{year}.csv",
                               INDEX_URL.format(year=year), offline, opener)
        with open(path, newline="", encoding="utf-8", errors="replace") as f:
            for row in csv.DictReader(f):
                if (row.get("EIN") or "").zfill(9) in eins:
                    yield {**{k.strip().upper(): (v or "").strip() for k, v in row.items() if k},
                           "INDEX_YEAR": year}


def latest_returns(rows):
    """One row per (EIN, tax period, form): the latest submission (an amended
    return replaces the original). 990-T and other types are dropped."""
    best = {}
    for r in rows:
        if r.get("RETURN_TYPE") not in FORMS:
            continue
        k = (r["EIN"].zfill(9), r["TAX_PERIOD"], r["RETURN_TYPE"])
        # OBJECT_ID starts with the processing year and month, so it orders
        # submissions; the index year breaks ties.
        rank = (r["INDEX_YEAR"], r.get("OBJECT_ID", ""))
        if k not in best or rank > best[k][0]:
            best[k] = (rank, r)
    return [r for _, r in sorted(best.values(), key=lambda x: (x[1]["EIN"], x[1]["TAX_PERIOD"],
                                                              x[1]["RETURN_TYPE"]))]


def zip_listing(root, url, offline, opener=_default_open) -> list:
    """Member names of a batch ZIP (cached)."""
    path = root / "listings" / (url.rsplit("/", 1)[-1] + ".json")
    if not path.exists():
        if offline:
            raise Offline(path.name)
        with open_remote_zip(url, opener) as z:
            names = z.namelist()
        private_write(path, json.dumps(names).encode())
    return json.loads(path.read_text())


def member_name(object_id):
    return f"{object_id}_public.xml"


def locate(root, row, urls_by_year, offline, opener=_default_open):
    """(zip URL, member path) holding the row's return, or (None, None)."""
    want = member_name(row["OBJECT_ID"])
    year = row["INDEX_YEAR"]
    # The batch a return sits in need not match its index year (an index_2020
    # row can be in a 2019 ZIP), so every year is searched, nearest first.
    urls = [u for y in sorted(urls_by_year, key=lambda y: (abs(y - year), y))
            for u in urls_by_year[y]]
    batch = row.get("XML_BATCH_ID")
    if batch:
        urls = [u for u in urls if u.rsplit("/", 1)[-1] == batch + ".zip"] + \
               [u for u in urls if u.rsplit("/", 1)[-1] != batch + ".zip"]
    for url in urls:
        for name in zip_listing(root, url, offline, opener):
            if name == want or name.endswith("/" + want):
                return url, name
    return None, None


def xml_for(root, row, urls_by_year, offline, opener=_default_open):
    """The return's XML bytes (cached), and the ZIP URL it came from."""
    path = root / "xml" / member_name(row["OBJECT_ID"])
    src = root / "xml" / (member_name(row["OBJECT_ID"]) + ".src")
    if path.exists():
        return path.read_bytes(), (src.read_text().strip() if src.exists() else None)
    # Offline, a return that the cached ZIP listings show is in no batch is
    # absent, not missing; locate raises Offline when a listing is uncached.
    # With no batch URLs nothing could be searched, so that is missing too.
    if offline and not any(urls_by_year.values()):
        raise Offline(path.name)
    url, name = locate(root, row, urls_by_year, offline, opener)
    if url is None:
        return None, None
    if offline:
        raise Offline(path.name)
    with open_remote_zip(url, opener) as z:
        data = z.read(name)
    private_write(path, data)
    private_write(src, url.encode())
    return data, url


# ── EO BMF ───────────────────────────────────────────────────────

def eo_bmf(root, eins, offline, opener=_default_open) -> dict:
    """{EIN: row} from the EO BMF region files. Absent = not on the current
    master file (terminated, revoked or merged)."""
    eins = {e.zfill(9) for e in eins}
    out = {}
    for region in EO_BMF_REGIONS:
        path = cached_or_fetch(root / "eo-bmf" / f"eo{region}.csv",
                               EO_BMF_URL.format(region=region), offline, opener)
        with open(path, newline="", encoding="utf-8", errors="replace") as f:
            for row in csv.DictReader(f):
                if (row.get("EIN") or "").zfill(9) in eins:
                    out[row["EIN"].zfill(9)] = row
    return out


# ── XML parsing ──────────────────────────────────────────────────

def _local(tag):
    return tag.rsplit("}", 1)[-1]


def _strip_ns(root):
    for el in root.iter():
        el.tag = _local(el.tag)
    return root


def _text(el, path):
    x = el.find(path)
    return x.text.strip() if x is not None and x.text else None


def _int(el, *paths):
    for p in paths:
        v = _text(el, p)
        if v is not None:
            try:
                return int(float(v))
            except ValueError:
                continue
    return None


def _business(el):
    parts = [_text(el, p) for p in ("BusinessNameLine1Txt", "BusinessNameLine2Txt",
                                    "BusinessNameLine1", "BusinessNameLine2")]
    return " ".join(p for p in parts if p) or None


def _person_or_org(grp, person_tag, org_tag):
    """('person', name) | ('org', name) | (None, None)."""
    p = _text(grp, person_tag)
    if p:
        return "person", p
    b = grp.find(org_tag)
    if b is not None:
        n = _business(b)
        if n:
            return "org", n
    return None, None


def parse(xml_bytes) -> dict:
    """Facts from one return: form, EIN, period, filer name, totals, grants
    paid (organisations and individuals), people (officers, directors,
    trustees, key employees) and whether it is a final return."""
    root = _strip_ns(ET.fromstring(xml_bytes))
    hdr = root.find("ReturnHeader")
    rtype = (_text(hdr, "ReturnTypeCd") or _text(hdr, "ReturnType") or "").upper().replace("-", "")
    filer = hdr.find("Filer")
    name_el = filer.find("BusinessName") if filer is not None else None
    out = {
        "form": FORMS.get(rtype, rtype),
        "ein": (_text(filer, "EIN") or "").zfill(9) if filer is not None else None,
        "filer_name": _business(name_el) if name_el is not None else None,
        "period_begin": _text(hdr, "TaxPeriodBeginDt"),
        "period_end": _text(hdr, "TaxPeriodEndDt"),
        "totals": {}, "grants": [], "people": [], "final_return": False,
    }
    data = root.find("ReturnData")
    if data is None:
        return out

    if rtype == "990":
        f = data.find("IRS990")
        if f is not None:
            out["totals"] = {
                "revenue": _int(f, "CYTotalRevenueAmt", "TotalRevenueGrp/TotalRevenueColumnAmt"),
                "expenses": _int(f, "CYTotalExpensesAmt"),
                "assets_eoy": _int(f, "TotalAssetsEOYAmt"),
                "grants_paid": _int(f, "CYGrantsAndSimilarPaidAmt"),
            }
            out["final_return"] = _text(f, "FinalReturnInd") == "X" or \
                _text(hdr, "FinalReturnInd") == "X"
            for g in f.findall("Form990PartVIISectionAGrp"):
                kind, n = _person_or_org(g, "PersonNm", "BusinessName")
                if kind == "person":
                    out["people"].append({"name": n, "title": _text(g, "TitleTxt") or ""})
        s = data.find("IRS990ScheduleI")
        if s is not None:
            for g in s.findall("RecipientTable"):
                b = g.find("RecipientBusinessName")
                n = _business(b) if b is not None else None
                amt = (_int(g, "CashGrantAmt") or 0) + (_int(g, "NonCashAssistanceAmt") or 0)
                if n:
                    out["grants"].append({"kind": "org", "recipient": n, "amount": amt,
                                          "recipient_ein": _text(g, "RecipientEIN")})
            # Schedule I Part III: grants to individuals, reported in aggregate
            for g in s.findall("GrantsOtherAsstToIndivInUSGrp"):
                out["grants"].append({"kind": "person", "recipient": None,
                                      "amount": _int(g, "CashGrantAmt") or 0})
    elif rtype == "990PF":
        f = data.find("IRS990PF")
        if f is not None:
            a = f.find("AnalysisOfRevenueAndExpenses")
            bs = f.find("Form990PFBalanceSheetsGrp")
            out["totals"] = {
                "revenue": _int(a, "TotalRevAndExpnssAmt") if a is not None else None,
                "expenses": _int(a, "TotalExpensesRevAndExpnssAmt") if a is not None else None,
                "assets_eoy": _int(bs, "TotalAssetsEOYAmt") if bs is not None else None,
                "grants_paid": _int(a, "ContriPaidRevAndExpnssAmt") if a is not None else None,
            }
            out["final_return"] = _text(f, "FinalReturnInd") == "X" or \
                _text(hdr, "FinalReturnInd") == "X"
            for g in f.iter("OfficerDirTrstKeyEmplGrp"):
                kind, n = _person_or_org(g, "PersonNm", "BusinessName")
                if kind == "person":
                    out["people"].append({"name": n, "title": _text(g, "TitleTxt") or ""})
            for g in f.iter("GrantOrContributionPdDurYrGrp"):
                kind, n = _person_or_org(g, "RecipientPersonNm", "RecipientBusinessName")
                if kind:
                    out["grants"].append({"kind": kind, "recipient": n if kind == "org" else None,
                                          "amount": _int(g, "Amt") or 0,
                                          "recipient_ein": None})
    elif rtype == "990EZ":
        f = data.find("IRS990EZ")
        if f is not None:
            out["totals"] = {
                "revenue": _int(f, "TotalRevenueAmt"),
                "expenses": _int(f, "TotalExpensesAmt"),
                "assets_eoy": _int(f, "Form990TotalAssetsGrp/EOYAmt"),
                "grants_paid": _int(f, "GrantsAndSimilarAmountsPaidAmt"),
            }
            out["final_return"] = _text(hdr, "FinalReturnInd") == "X" or \
                _text(f, "FinalReturnInd") == "X"
            for g in f.findall("OfficerDirectorTrusteeEmplGrp"):
                kind, n = _person_or_org(g, "PersonNm", "BusinessName")
                if kind == "person":
                    out["people"].append({"name": n, "title": _text(g, "TitleTxt") or ""})
    return out


def load_filings(root=None) -> dict:
    """filings.json: {document ID: {object_id, ein, tax_period, form}}, or {}."""
    root = root or cache_root()
    p = root / "filings.json"
    return json.loads(p.read_text()) if p.exists() else {}
