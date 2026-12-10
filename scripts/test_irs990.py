"""Tests for the IRS 990 sweep (SRC-025, ticket 67):
cd scripts && python3 -m unittest test_irs990

Synthetic returns, EINs and names only (no real filer or person). The
network is never used: a fake opener serves an in-memory ZIP with HTTP
Range semantics, and $UNIFY_CACHE_DIR points at a temp directory.
"""
import copy
import io
import json
import os
import pathlib
import stat
import sys
import tempfile
import unittest
import zipfile
from unittest import mock

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
with tempfile.TemporaryDirectory() as _root, \
        mock.patch.dict(os.environ, {"UNIFY_CACHE_DIR": _root}):
    import _irs990  # noqa: E402
    import _match  # noqa: E402
    import candidate_sweep as cs  # noqa: E402
    import irs990_sweep as sweep  # noqa: E402
    import propublica_enrich  # noqa: E402

NS = 'xmlns="http://www.irs.gov/efile"'


def header(rtype, ein, end="2019-12-31"):
    return (f'<ReturnHeader><ReturnTypeCd>{rtype}</ReturnTypeCd>'
            f'<TaxPeriodBeginDt>{end[:4]}-01-01</TaxPeriodBeginDt><TaxPeriodEndDt>{end}</TaxPeriodEndDt>'
            f'<Filer><EIN>{ein}</EIN><BusinessName><BusinessNameLine1Txt>QUILLON TEST FUND'
            f'</BusinessNameLine1Txt></BusinessName></Filer></ReturnHeader>')


R990 = f'''<Return {NS}>{header("990", "000000001")}<ReturnData>
<IRS990><CYTotalRevenueAmt>1000</CYTotalRevenueAmt><CYTotalExpensesAmt>900</CYTotalExpensesAmt>
<TotalAssetsEOYAmt>5000</TotalAssetsEOYAmt><CYGrantsAndSimilarPaidAmt>300</CYGrantsAndSimilarPaidAmt>
<MissionDesc>NARRATIVE MUST NOT BE COPIED</MissionDesc>
<Form990PartVIISectionAGrp><PersonNm>ZELDA QUIXWELL</PersonNm><TitleTxt>CHAIR</TitleTxt></Form990PartVIISectionAGrp>
<Form990PartVIISectionAGrp><PersonNm>PELLAM VORNSBY</PersonNm><TitleTxt>DIRECTOR</TitleTxt></Form990PartVIISectionAGrp>
<Form990PartVIISectionAGrp><BusinessName><BusinessNameLine1Txt>TRUSTCO</BusinessNameLine1Txt></BusinessName></Form990PartVIISectionAGrp>
</IRS990>
<IRS990ScheduleI>
<RecipientTable><RecipientBusinessName><BusinessNameLine1Txt>Ombrel Institute</BusinessNameLine1Txt></RecipientBusinessName><CashGrantAmt>200</CashGrantAmt></RecipientTable>
<RecipientTable><RecipientBusinessName><BusinessNameLine1Txt>Ombrel Institute</BusinessNameLine1Txt></RecipientBusinessName><CashGrantAmt>50</CashGrantAmt></RecipientTable>
<RecipientTable><RecipientBusinessName><BusinessNameLine1Txt>Ombrell Institutes</BusinessNameLine1Txt></RecipientBusinessName><CashGrantAmt>50</CashGrantAmt></RecipientTable>
<GrantsOtherAsstToIndivInUSGrp><CashGrantAmt>10</CashGrantAmt></GrantsOtherAsstToIndivInUSGrp>
</IRS990ScheduleI></ReturnData></Return>'''

R990PF = f'''<Return {NS}>{header("990PF", "000000002", "2020-12-31")}<ReturnData><IRS990PF>
<AnalysisOfRevenueAndExpenses><TotalRevAndExpnssAmt>70</TotalRevAndExpnssAmt>
<TotalExpensesRevAndExpnssAmt>80</TotalExpensesRevAndExpnssAmt><ContriPaidRevAndExpnssAmt>60</ContriPaidRevAndExpnssAmt>
</AnalysisOfRevenueAndExpenses>
<Form990PFBalanceSheetsGrp><TotalAssetsEOYAmt>900</TotalAssetsEOYAmt></Form990PFBalanceSheetsGrp>
<OfficerDirTrstKeyEmplInfoGrp><OfficerDirTrstKeyEmplGrp><PersonNm>WENDRA HOLLISK</PersonNm><TitleTxt>TRUSTEE</TitleTxt></OfficerDirTrstKeyEmplGrp></OfficerDirTrstKeyEmplInfoGrp>
<SupplementaryInformationGrp>
<GrantOrContributionPdDurYrGrp><RecipientPersonNm>PRIVATE GRANTEE NAME</RecipientPersonNm><Amt>40</Amt></GrantOrContributionPdDurYrGrp>
<GrantOrContributionPdDurYrGrp><RecipientBusinessName><BusinessNameLine1Txt>OMBREL INSTITUTE</BusinessNameLine1Txt></RecipientBusinessName><Amt>20</Amt></GrantOrContributionPdDurYrGrp>
</SupplementaryInformationGrp></IRS990PF></ReturnData></Return>'''

R990EZ = f'''<Return {NS}>{header("990EZ", "000000003", "2018-12-31")}<ReturnData><IRS990EZ>
<TotalRevenueAmt>5</TotalRevenueAmt><TotalExpensesAmt>6</TotalExpensesAmt>
<Form990TotalAssetsGrp><EOYAmt>7</EOYAmt></Form990TotalAssetsGrp>
<OfficerDirectorTrusteeEmplGrp><PersonNm>ZELDA QUIXWELL</PersonNm><TitleTxt>PRESIDENT</TitleTxt></OfficerDirectorTrusteeEmplGrp>
</IRS990EZ></ReturnData></Return>'''

ENTITIES = {
    "quillon_fund": {"name": "Quillon Test Fund", "@type": {"Organization": True, "Foundation": True}},
    "ombrel": {"name": "Ombrel Institute", "@type": {"Organization": True}},
    "zelda_quixwell": {"name": "Zelda Quixwell", "@type": {"Person": True}},
}


class FakeResp(io.BytesIO):
    def __init__(self, data, status=200, headers=None):
        super().__init__(data)
        self.status, self.headers = status, headers or {}

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.close()


class FakeHTTP:
    """Serves {url: bytes} with HEAD and Range support; counts calls."""

    def __init__(self, files):
        self.files, self.calls = files, []

    def __call__(self, req):
        url = req.full_url
        self.calls.append((req.get_method(), url))
        data = self.files[url]
        if req.get_method() == "HEAD":
            return FakeResp(b"", headers={"Content-Length": str(len(data))})
        rng = req.get_header("Range")
        if rng:
            a, b = rng.split("=")[1].split("-")
            return FakeResp(data[int(a):int(b) + 1], status=206)
        return FakeResp(data)


def make_zip(members):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", zipfile.ZIP_DEFLATED) as z:
        for name, data in members.items():
            z.writestr(name, data)
        for i in range(200):   # padding so the reader cannot fetch it in one go
            z.writestr(f"filler/{i:04d}_public.xml", os.urandom(4096))
    return buf.getvalue()


class ParseTest(unittest.TestCase):
    def test_990(self):
        p = _irs990.parse(R990.encode())
        self.assertEqual((p["form"], p["ein"], p["period_end"]), ("990", "000000001", "2019-12-31"))
        self.assertEqual(p["totals"], {"revenue": 1000, "expenses": 900, "assets_eoy": 5000,
                                       "grants_paid": 300})
        self.assertEqual([x["name"] for x in p["people"]], ["ZELDA QUIXWELL", "PELLAM VORNSBY"])
        orgs = [g for g in p["grants"] if g["kind"] == "org"]
        self.assertEqual(len(orgs), 3)
        self.assertEqual([g["recipient"] for g in p["grants"] if g["kind"] == "person"], [None])

    def test_990pf_individual_grantee_never_named(self):
        p = _irs990.parse(R990PF.encode())
        self.assertEqual(p["form"], "990-PF")
        self.assertEqual(p["totals"]["assets_eoy"], 900)
        self.assertEqual([x["name"] for x in p["people"]], ["WENDRA HOLLISK"])
        self.assertNotIn("PRIVATE GRANTEE NAME", json.dumps(p))

    def test_990ez(self):
        p = _irs990.parse(R990EZ.encode())
        self.assertEqual((p["form"], p["totals"]["assets_eoy"]), ("990-EZ", 7))
        self.assertEqual(len(p["people"]), 1)


class IndexTest(unittest.TestCase):
    def test_latest_returns_skips_990t_and_keeps_amended(self):
        rows = [
            {"EIN": "1", "TAX_PERIOD": "201912", "RETURN_TYPE": "990", "OBJECT_ID": "2020001", "INDEX_YEAR": 2020},
            {"EIN": "1", "TAX_PERIOD": "201912", "RETURN_TYPE": "990", "OBJECT_ID": "2021009", "INDEX_YEAR": 2021},
            {"EIN": "1", "TAX_PERIOD": "201912", "RETURN_TYPE": "990T", "OBJECT_ID": "2020002", "INDEX_YEAR": 2020},
        ]
        out = _irs990.latest_returns(rows)
        self.assertEqual([r["OBJECT_ID"] for r in out], ["2021009"])


class RemoteZipTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.tmp.name) / "irs990"
        self.zurl = "https://apps.irs.gov/pub/epostcard/990/xml/2020/download990xml_2020_1.zip"
        self.blob = make_zip({"999_public.xml": R990.encode()})
        self.http = FakeHTTP({self.zurl: self.blob})

    def tearDown(self):
        self.tmp.cleanup()

    def test_reads_member_with_ranges_and_caches_private(self):
        row = {"OBJECT_ID": "999", "INDEX_YEAR": 2021}   # index year != ZIP year
        data, url = _irs990.xml_for(self.root, row, {2021: [], 2020: [self.zurl]}, False, self.http)
        self.assertEqual(data, R990.encode())
        self.assertEqual(url, self.zurl)
        # range reads only: far fewer bytes than the whole batch
        self.assertLess(len([c for c in self.http.calls if c[0] == "GET"]), 20)
        path = self.root / "xml" / "999_public.xml"
        self.assertEqual(stat.S_IMODE(path.stat().st_mode), 0o600)
        self.assertEqual(stat.S_IMODE(path.parent.stat().st_mode), 0o700)
        # second read: cache only, no network
        n = len(self.http.calls)
        self.assertEqual(_irs990.xml_for(self.root, row, {}, True, self.http)[0], R990.encode())
        self.assertEqual(len(self.http.calls), n)

    def test_offline_missing_raises(self):
        # no batch URLs: nothing searched, so missing rather than absent
        with self.assertRaises(_irs990.Offline):
            _irs990.xml_for(self.root, {"OBJECT_ID": "1", "INDEX_YEAR": 2020}, {}, True, self.http)
        # the batch listing is not cached
        with self.assertRaises(_irs990.Offline):
            _irs990.xml_for(self.root, {"OBJECT_ID": "1", "INDEX_YEAR": 2020},
                            {2020: [self.zurl]}, True, self.http)
        # listed, but the return itself is not cached
        _irs990.zip_listing(self.root, self.zurl, False, self.http)
        n = len(self.http.calls)
        with self.assertRaises(_irs990.Offline):
            _irs990.xml_for(self.root, {"OBJECT_ID": "999", "INDEX_YEAR": 2020},
                            {2020: [self.zurl]}, True, self.http)
        self.assertEqual(len(self.http.calls), n)

    def test_offline_absent_from_cached_listings(self):
        # a return the cached listings show is in no batch is absent, not missing
        _irs990.zip_listing(self.root, self.zurl, False, self.http)
        n = len(self.http.calls)
        row = {"OBJECT_ID": "404", "INDEX_YEAR": 2020}
        self.assertEqual(_irs990.xml_for(self.root, row, {2020: [self.zurl]}, True, self.http),
                         (None, None))
        self.assertEqual(len(self.http.calls), n)

    def test_not_in_any_batch(self):
        row = {"OBJECT_ID": "404", "INDEX_YEAR": 2020}
        self.assertEqual(_irs990.xml_for(self.root, row, {2020: [self.zurl]}, False, self.http),
                         (None, None))


def filing(xml, eid="quillon_fund", oid="111"):
    p = _irs990.parse(xml.encode())
    return (eid, {"OBJECT_ID": oid, "TAX_PERIOD": p["period_end"][:7].replace("-", "")}, p,
            "https://example.invalid/batch.zip")


class BuildTest(unittest.TestCase):
    def test_exact_matches_only_people_unnamed(self):
        m = sweep.build(ENTITIES, [filing(R990), filing(R990PF, oid="222")], "2026-12-10")
        did = "IRS990-000000001-201912"
        self.assertEqual(set(m["documents"]), {did, "IRS990-000000002-202012"})
        # one flow per return and recipient, amounts summed; fuzzy recipient not written
        f = m["flows"]["irs990_quillon_fund_to_ombrel_2019"]
        self.assertEqual((f["amount"], f["flow_type"], f["evidence"]), ("$250", "donation", {did: "financial_record"}))
        self.assertEqual(m["stats"]["grants_fuzzy_or_tie"], 1)
        self.assertEqual(m["stats"]["grants_individual"], 2)
        e = m["entities"]["quillon_fund"]
        self.assertEqual(e["evidence"][did], "financial_record")
        self.assertEqual(e["connection_details"]["zelda_quixwell"]["confidence"], "low")
        self.assertEqual(e["connection_details"]["ombrel"]["rel_type"], "financial")
        self.assertEqual(sorted(m["documents"][did]["mentions"]), ["ombrel", "quillon_fund", "zelda_quixwell"])
        text = sweep.render(m, ["quillon_fund: checked"], "2026-12-10")
        for secret in ("PELLAM", "VORNSBY", "WENDRA", "PRIVATE GRANTEE", "NARRATIVE", "CHAIR"):
            self.assertNotIn(secret, text.upper() if secret != "CHAIR" else text)
        self.assertTrue(text.startswith("// GENERATED by scripts/irs990_sweep.py"))
        self.assertEqual(m["manifest"][did]["object_id"], "111")

    def test_summary_allowlisted_and_names_no_one(self):
        m = sweep.build(ENTITIES, [filing(R990), filing(R990PF, oid="222")], "2026-12-10")
        data = json.loads(sweep.render_summary(m))
        self.assertEqual(set(data), set(sweep.allow.IRS990_SUMMARY))
        self.assertEqual(data["source"], "SRC-025")
        recs = data["foundations"]["quillon_fund"]
        self.assertEqual(set(recs), set(sweep.allow.IRS990_FOUNDATION))
        by_year = {f["tax_year"]: f for f in recs["filings"]}
        f19 = by_year[2019]
        self.assertEqual(set(f19), set(sweep.allow.IRS990_FILING))
        self.assertEqual((f19["document_id"], f19["form"], f19["revenue"], f19["expenses"],
                          f19["assets_eoy"], f19["grants_paid"]),
                         ("IRS990-000000001-201912", "990", 1000, 900, 5000, 300))
        # grants to graph entities only, by entity ID, summed; fuzzy and individual grants left out
        self.assertEqual(f19["grants"], [{"recipient": "ombrel", "amount": 250}])
        self.assertEqual(by_year[2020]["grants"], [{"recipient": "ombrel", "amount": 20}])
        text = sweep.render_summary(m).upper()
        for secret in ("ZELDA", "QUIXWELL", "PELLAM", "WENDRA", "PRIVATE GRANTEE", "NARRATIVE",
                       "OMBRELL", "QUILLON TEST FUND", "CHAIR"):
            self.assertNotIn(secret, text)
        self.assertEqual(sweep.render_summary(m), sweep.render_summary(m))

    def test_existing_details_get_citation_only(self):
        ents = copy.deepcopy(ENTITIES)
        ents["quillon_fund"]["connection_details"] = {"zelda_quixwell": {"confidence": "high"}}
        m = sweep.build(ents, [filing(R990)], "2026-12-10")
        self.assertEqual(m["entities"]["quillon_fund"]["connection_details"]["zelda_quixwell"],
                         {"evidence": {"IRS990-000000001-201912": "financial_record"}})

    def test_confirm_ein(self):
        ent = {"id": "quillon_fund", **ENTITIES["quillon_fund"]}
        self.assertTrue(sweep.confirm_ein(ent, [{"TAXPAYER_NAME": "QUILLON TEST FUND INC"}]))
        self.assertFalse(sweep.confirm_ein(ent, [{"TAXPAYER_NAME": "QUILLON FUND"}]))

    def test_rerun_same_body_is_noop(self):
        m = sweep.build(ENTITIES, [filing(R990)], "2026-12-10")
        a = sweep.render(m, [], "2026-12-10")
        b = sweep.render(m, [], "2027-01-01")
        self.assertNotEqual(a, b)
        self.assertEqual(sweep._body(a), sweep._body(b))


class MatcherParityTest(unittest.TestCase):
    """Ticket 83: a 990 officer name is connected by irs990_sweep exactly when
    candidate dedup would drop it as an existing entity, so no name falls
    through both (or lands in both)."""

    ENTS = {"zelda_quixwell": {"name": "Zelda Quixwell", "@type": {"Person": True}},
            "orrin_blatch": {"name": "Orrin Blatchford", "aliases": ["Orrin P. Blatchford Jr."],
                             "@type": {"Person": True}},
            "pell_a": {"name": "Pellam Vornsby", "@type": {"Person": True}},
            "pell_b": {"name": "Pellam Vornsby", "@type": {"Person": True}}}
    NAMES = ["ZELDA QUIXWELL", "ZELDA K QUIXWELL", "QUIXWELL, ZELDA", "ORRIN P BLATCHFORD JR",
             "ORRIN BLATCHFORD", "PELLAM VORNSBY", "ZELDA QUIXWEL", "WENDRA HOLLISK", "DR ZELDA QUIXWELL"]

    def test_parity(self):
        people = sweep.matcher(self.ENTS, "Person")
        ents = [{"id": k, **v} for k, v in self.ENTS.items()]
        dedup = _match.Matcher(ents, _match.entity_names, ident=lambda e: e["id"])
        for raw in self.NAMES:
            name = cs.display_name(cs.clean(raw))
            dropped = cs.entity_dedup(dedup, cs.variants([name]))[0] == "drop"
            connected, _ = sweep.exact(people, raw, person=True)
            # a tie in dedup's exact tier drops without an entity to connect: never both
            if connected:
                self.assertTrue(dropped, raw)
            elif dropped:
                hit, competing = dedup.match_one(cs.variants([name]))
                self.assertTrue(competing, f"{raw}: dropped by dedup but not connected")


class CandidateFeedTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = pathlib.Path(self.tmp.name)
        for oid, xml in (("111", R990), ("222", R990PF), ("333", R990EZ)):
            _irs990.private_write(self.root / "xml" / f"{oid}_public.xml", xml.encode())
        manifest = {"IRS990-000000001-201912": {"object_id": "111"},
                    "IRS990-000000002-202012": {"object_id": "222"},
                    "IRS990-000000003-201812": {"object_id": "333"}}
        _irs990.private_write(self.root / "filings.json", json.dumps(manifest).encode())

    def tearDown(self):
        self.tmp.cleanup()

    def test_records_from_registered_returns_only(self):
        reg = {"IRS990-000000001-201912", "IRS990-000000003-201812"}
        recs = cs.irs990_records(reg, root=self.root)
        names = {r["name"]: r["slug"] for r in recs}
        # unregistered 990-PF's trustee is not raised; smallest return ID kept
        self.assertEqual(names, {"Zelda Quixwell": "IRS990-000000001-201912",
                                 "Pellam Vornsby": "IRS990-000000001-201912"})
        self.assertTrue(all(r["src"] == cs.SRC_IRS990 for r in recs))

    def test_990_people_are_hashed_and_entities_dropped(self):
        recs = cs.irs990_records({"IRS990-000000001-201912"}, root=self.root)
        stats = cs.Stats()
        ents = {"zelda_quixwell": {"name": "Zelda Quixwell"}}
        groups = cs.sweep(ents, recs, {}, stats)
        self.assertEqual(list(groups), ["pellam_vornsby"])
        g = groups["pellam_vornsby"]
        self.assertIsNone(g["public"])
        self.assertEqual(g["extractions"], {cs.SRC_IRS990: "IRS990-000000001-201912"})
        ematch = _match.Matcher([{"id": k, **v} for k, v in ents.items()], _match.entity_names,
                                ident=lambda e: e["id"])
        local = {"salt": "ab" * 32, "protected": {}, "hashed": {}}
        out = cs.merge({}, groups, ematch, local, "2026-12-10", stats)
        self.assertEqual(len(out), 1)
        rec = next(iter(out.values()))
        self.assertIn("key_hash", rec)
        self.assertNotIn("name", rec)
        self.assertNotIn("Pellam", json.dumps(out))
        self.assertNotIn("IRS990-000000001-201912", json.dumps(out))

    def test_plain_record_gets_hashed_990_value(self):
        recs = {"zelda_quixwell": {"key": "zelda_quixwell", "name": "Zelda Quixwell",
                                   "extractions": {cs.SRC_IRS990: "IRS990-000000001-201912",
                                                   cs.SRC_EXPOSED: "zelda-quixwell"}},
                "h": {"key_hash": "sha256:" + "0" * 64,
                      "extractions": {cs.SRC_IRS990: "sha256:" + "1" * 64}}}
        cs.hash_irs990_on_plain(recs, "ab" * 32)
        v = recs["zelda_quixwell"]["extractions"][cs.SRC_IRS990]
        self.assertEqual(v, cs.sha("ab" * 32, cs.SRC_IRS990, "IRS990-000000001-201912"))
        self.assertEqual(recs["zelda_quixwell"]["extractions"][cs.SRC_EXPOSED], "zelda-quixwell")
        cs.hash_irs990_on_plain(recs, "ab" * 32)   # idempotent
        self.assertEqual(recs["zelda_quixwell"]["extractions"][cs.SRC_IRS990], v)

    def test_no_manifest_means_carry(self):
        self.assertIsNone(cs.irs990_records(set(), root=self.root / "absent"))


class ProPublicaLeadTest(unittest.TestCase):
    def test_writes_shared_cache_only(self):
        with tempfile.TemporaryDirectory() as root, \
                mock.patch.dict(os.environ, {"UNIFY_CACHE_DIR": root}), \
                mock.patch.object(propublica_enrich._match, "load_entities", return_value={}), \
                mock.patch.object(propublica_enrich, "EXTRA_SEARCHES", {}), \
                mock.patch.object(propublica_enrich, "api_get", return_value=None), \
                mock.patch("sys.stdout", new_callable=io.StringIO):
            before = set(pathlib.Path(propublica_enrich.__file__).parent.iterdir())
            propublica_enrich.main()
            out = pathlib.Path(root) / "propublica" / "propublica_enriched.json"
            self.assertTrue(out.exists())
            self.assertEqual(stat.S_IMODE(out.stat().st_mode), 0o600)
            self.assertEqual(set(pathlib.Path(propublica_enrich.__file__).parent.iterdir()), before)


if __name__ == "__main__":
    unittest.main()
