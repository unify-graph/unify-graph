#!/usr/bin/env python3
"""FAA Releasable Aircraft Registry overlay (SRC-018, ADR-006).

Downloads the FAA bulk registry ZIP, looks up the N-numbers of the graph's
Aircraft entities, and writes two CUE overlays (package creeps):

  faa_ids.cue        external_ids.faa on Aircraft entities only
  faa_documents.cue  one #Document (doc_type "registry_record") per FAA
                     registration / deregistration record of those airframes,
                     cited as "documentary" evidence on the aircraft entity
                     and on registered-owner entities already in the graph.

Roles (ADR-006): evidence + N-number ID overlay for Aircraft entities only.
This script never creates entities or candidates. Registrants that are not in
the graph, and fuzzy owner matches, are printed for the ticket's Comments.

Owner matching is limited to the registrants on the cited records (not the
whole registry), on normalised name + aliases.

The ZIP and its extract are untrusted data: they live in a gitignored cache
(.cache/faa/), are extracted member-by-member (basename *.txt only) into a
fresh empty directory, and are only parsed as CSV. Run with `python3 -I`.

Usage:
  python3 -I scripts/faa_registry.py [--zip PATH] [--dry-run]
"""
import argparse
import csv
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))  # -I drops the script dir
import _cache  # noqa: E402
import _docs  # noqa: E402

URL = "https://registry.faa.gov/database/ReleasableAircraft.zip"
UA = "Mozilla/5.0 (X11; Linux x86_64) unify-graph-faa-overlay/1.0"
SOURCE = "FAA Releasable Aircraft Registry"
REPO = Path(__file__).resolve().parent.parent
CACHE = _cache.cache_dir("faa")
WANTED = {"MASTER.txt", "DEREG.txt", "ACFTREF.txt"}

N_RE = re.compile(r"\bN([1-9][0-9]{0,4}[A-HJ-NP-Z]{0,2})\b")
CORP = {"INC", "LLC", "LTD", "CORP", "CORPORATION", "CO", "COMPANY", "LP", "LLP", "THE"}


def cue_export(expr):
    cmd = ["mise", "exec", "--", "cue"] if shutil.which("mise") else ["cue"]
    out = subprocess.run(cmd + ["export", "-e", expr, "."], cwd=REPO,
                         check=True, capture_output=True, text=True)
    return json.loads(out.stdout)


def download(dest):
    req = urllib.request.Request(URL, headers={"User-Agent": UA})
    tmp = dest.with_suffix(".part")
    with urllib.request.urlopen(req, timeout=300) as resp, open(tmp, "wb") as f:
        shutil.copyfileobj(resp, f)
    tmp.replace(dest)


def extract(zip_path):
    """Extract the wanted members into a fresh empty directory."""
    out = CACHE / "extract"
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    with zipfile.ZipFile(zip_path) as z:
        for info in z.infolist():
            name = os.path.basename(info.filename)
            if info.is_dir() or name not in WANTED or name != info.filename:
                continue
            with z.open(info) as src, open(out / name, "wb") as dst:
                shutil.copyfileobj(src, dst)
    missing = WANTED - {p.name for p in out.iterdir()}
    if missing:
        sys.exit(f"ZIP lacks expected files: {sorted(missing)}")
    return out


def read_csv(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        r = csv.reader(f)
        hdr = [h.strip() for h in next(r)]
        for row in r:
            yield {k: v.strip() for k, v in zip(hdr, row) if k}


def iso(d):
    return f"{d[:4]}-{d[4:6]}-{d[6:8]}" if re.fullmatch(r"\d{8}", d or "") else ""


def norm(name):
    toks = re.sub(r"[^A-Z0-9 ]", " ", name.upper()).split()
    return frozenset(t for t in toks if t not in CORP)


def title(s):
    return " ".join(w if w in ("LLC", "LP", "LLP") else w.capitalize() for w in s.split())


def cue_str(s):
    return json.dumps(s, ensure_ascii=False)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--zip", type=Path, help="use an already-downloaded ZIP")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    CACHE.mkdir(parents=True, exist_ok=True)
    zip_path = args.zip or CACHE / "ReleasableAircraft.zip"
    if not args.zip:
        download(zip_path)
    sha = hashlib.sha256(zip_path.read_bytes()).hexdigest()
    data = extract(zip_path)

    entities = cue_export("entities")
    aircraft = {}
    for eid, e in sorted(entities.items()):
        if "Aircraft" not in (e.get("@type") or {}):
            continue
        tails = set()
        known = (e.get("external_ids") or {}).get("faa")
        if known:
            tails.add(known.removeprefix("N"))
        text = " ".join([e.get("name", ""), e.get("notes", ""), *(e.get("evidence") or {})])
        tails |= set(N_RE.findall(text))
        aircraft[eid] = sorted(tails)

    wanted = {t for ts in aircraft.values() for t in ts}
    models = {r["CODE"]: f'{r["MFR"].title()} {r["MODEL"]}' for r in read_csv(data / "ACFTREF.txt")}
    master = {r["N-NUMBER"]: r for r in read_csv(data / "MASTER.txt") if r["N-NUMBER"] in wanted}
    dereg = {}
    for r in read_csv(data / "DEREG.txt"):
        if r["N-NUMBER"] in wanted:
            dereg.setdefault(r["N-NUMBER"], []).append(r)

    # Owner matching: only against the graph's entities, names + aliases.
    index = {}
    for eid, e in entities.items():
        for n in [e.get("name", ""), *(e.get("aliases") or [])]:
            if norm(n):
                index.setdefault(norm(n), set()).add(eid)

    docs, ids, evidence, report = {}, {}, {}, []
    for eid, tails in aircraft.items():
        for tail in tails:
            n = "N" + tail
            m = master.get(tail)
            airframe = (m["SERIAL NUMBER"], m["MFR MDL CODE"]) if m else None
            recs = []
            if m:
                recs.append(("registration", iso(m["CERT ISSUE DATE"]) or iso(m["LAST ACTION DATE"]),
                             m["NAME"], m["CITY"], m["STATE"], m["SERIAL NUMBER"], m["MFR MDL CODE"],
                             [m.get(f"OTHER NAMES({i})", "") for i in range(1, 6)], ""))
            for d in dereg.get(tail, []):
                if airframe and (d["SERIAL-NUMBER"], d["MFR-MDL-CODE"]) != airframe:
                    report.append(f"{n}: skipped DEREG record for another airframe (s/n {d['SERIAL-NUMBER']})")
                    continue
                recs.append(("deregistration", iso(d["CANCEL-DATE"]), d["NAME"], d["CITY-MAIL"],
                             d["STATE-ABBREV-MAIL"], d["SERIAL-NUMBER"], d["MFR-MDL-CODE"],
                             [d.get(f"OTHER-NAMES({i})", "") for i in range(1, 6)], d.get("EXP-COUNTRY", "")))
            if not recs:
                report.append(f"{n} ({eid}): not in MASTER or DEREG; no FAA id written")
                continue
            ids[eid] = ids.get(eid) or n
            for kind, date, owner, city, state, serial, code, others, exp in recs:
                doc_id = f"FAA-{n}-{date}"
                mentions = {eid}
                where = ", ".join(x for x in (title(city), state) if x)
                if kind == "registration":
                    desc = (f"FAA registry: {n}, {models.get(code, code)} s/n {serial}, "
                            f"current registrant {title(owner)} ({where}), certificate issued {date}")
                else:
                    desc = (f"FAA deregistration: {n}, {models.get(code, code)} s/n {serial}, "
                            f"last registrant {title(owner)} ({where}), cancelled {date}"
                            + (f", exported to {exp.title()}" if exp else ""))
                for o in [owner, *others]:
                    if not o:
                        continue
                    hit = index.get(norm(o))
                    if hit:
                        mentions |= hit
                        report.append(f"{doc_id}: owner '{o}' matched {sorted(hit)}")
                    else:
                        fuzzy = sorted({x for k, v in index.items() if len(k & norm(o)) >= 2 for x in v})
                        report.append(f"{doc_id}: owner '{o}' not in graph"
                                      + (f" (fuzzy, not cited: {fuzzy})" if fuzzy else ""))
                docs[doc_id] = {"description": desc, "date": date, "mentions": sorted(mentions)}
                for x in mentions:
                    evidence.setdefault(x, set()).add(doc_id)

    stamp = datetime.now(timezone.utc).strftime("%Y-%m-%d")
    head = [
        "// GENERATED by scripts/faa_registry.py; do not edit by hand.",
        f"// Source: SRC-018 {SOURCE} ({URL})",
        f"// Retrieved {stamp}; ZIP sha256 {sha}",
    ]
    ids_cue = head + ["// N-numbers for Aircraft entities only (ADR-006).", "package creeps", "", "entities: {"]
    ids_cue += [f"\t{eid}: external_ids: faa: {cue_str(n)}" for eid, n in sorted(ids.items())] + ["}", ""]

    docs_cue = head + ["// Registry records cited as documentary evidence (ADR-005).", "package creeps", "", "documents: {"]
    # Ticket 28: an ID another file owns gets only `mentions` here.
    foreign = _docs.owned_elsewhere("faa_documents.cue")
    for doc_id, d in sorted(docs.items()):
        if doc_id in foreign:
            docs_cue.append(f"\t{cue_str(doc_id)}: mentions: {{"
                            + ", ".join(f"{m}: true" for m in d["mentions"]) + "}")
            continue
        docs_cue += [f"\t{cue_str(doc_id)}: {{",
                     f"\t\tdescription: {cue_str(d['description'])}",
                     '\t\tdoc_type:    "registry_record"',
                     f"\t\tsource:      {cue_str(SOURCE)}",
                     f"\t\tdate:        {cue_str(d['date'])}",
                     "\t\tmentions: {" + ", ".join(f"{m}: true" for m in d["mentions"]) + "}",
                     "\t}"]
    docs_cue += ["}", "", "entities: {"]
    for eid, keys in sorted(evidence.items()):
        docs_cue.append(f"\t{eid}: evidence: {{" + ", ".join(f"{cue_str(k)}: \"documentary\"" for k in sorted(keys)) + "}")
    docs_cue += ["}", ""]

    for line in report:
        print(line)
    if args.dry_run:
        print("\n".join(ids_cue + docs_cue))
        return
    (REPO / "faa_ids.cue").write_text("\n".join(ids_cue))
    (REPO / "faa_documents.cue").write_text("\n".join(docs_cue))
    print(f"wrote faa_ids.cue ({len(ids)} ids), faa_documents.cue ({len(docs)} documents)")


if __name__ == "__main__":
    main()
