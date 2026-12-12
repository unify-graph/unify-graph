"""Tests for scripts/check_site_data.py: cd scripts && python3 -m unittest test_check_site_data"""
import json
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check_site_data as csd  # noqa: E402
import enrichment_allowlist as allowlist  # noqa: E402
import propublica_enrich  # noqa: E402
import wikidata_enrich  # noqa: E402

REPO = pathlib.Path(__file__).resolve().parent.parent

CLEAN = {"bill_clinton": {"qid": "Q1124", "properties": {"occupation": ["lawyer"], "industry": ["email"]}}}


class SiteData(unittest.TestCase):
    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())

    def write_wd(self, data):
        (self.dir / "wikidata_enriched.json").write_text(json.dumps(data))

    def run_check(self):
        return list(csd.problems(self.dir))

    def test_empty_dir_ok(self):
        self.assertEqual(self.run_check(), [])

    def test_clean_wikidata_ok(self):
        # the word "email" as a value is fine; only the key and addresses are not
        self.write_wd(CLEAN)
        self.assertEqual(self.run_check(), [])

    def test_propublica_file_fails(self):
        (self.dir / "propublica_enriched.json").write_text("{}")
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("propublica_enriched.json", p[0])

    def test_empty_export_fails(self):
        # graph.gexf once built as 0 bytes without failing the build (ticket 65)
        (self.dir / "graph.gexf").write_bytes(b"")
        (self.dir / "graph.json").write_text("{}")
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("graph.gexf", p[0])
        self.assertIn("empty", p[0])

    def test_forbidden_keys_fail(self):
        for key in sorted(csd.FORBIDDEN_KEYS):
            with self.subTest(key=key):
                self.write_wd({"x": {"properties": {key: ["Someone"]}}})
                p = self.run_check()
                self.assertEqual(len(p), 1)
                self.assertIn(repr(key), p[0])

    def test_email_value_fails(self):
        self.write_wd({"x": {"properties": {"employer": ["mailto:someone@example.org"]}}})
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("email-shaped", p[0])

    def test_unexpected_property_fails(self):
        self.write_wd({"x": {"qid": "Q1", "properties": {"occupation": ["a"], "net_worth": ["1"]}}})
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("'net_worth' not allowlisted", p[0])

    def test_unexpected_record_key_fails(self):
        self.write_wd({"x": {"qid": "Q1", "properties": {}, "notes": "hi"}})
        p = self.run_check()
        self.assertEqual(len(p), 1)
        self.assertIn("'notes' not allowlisted", p[0])

    def test_committed_enrichment_is_allowlisted(self):
        # the file build.sh copies to site/data passes the check today
        src = REPO / "scripts" / "wikidata_enriched.json"
        self.write_wd(json.loads(src.read_text(encoding="utf-8")))
        self.assertEqual(self.run_check(), [])

    def test_main_exit_codes(self):
        self.write_wd(CLEAN)
        self.assertEqual(csd.main(["x", str(self.dir)]), 0)
        (self.dir / "propublica_enriched.json").write_text("{}")
        self.assertEqual(csd.main(["x", str(self.dir)]), 1)


def _summary(recipient="org_b", extra=None):
    filing = {"document_id": "IRS990-000000001-202012", "form": "990", "tax_year": 2020,
              "tax_period_end": "2020-12-31", "revenue": 10, "expenses": 5,
              "assets_eoy": 7, "grants_paid": None,
              "grants": [{"recipient": recipient, "amount": 3}]}
    filing.update(extra or {})
    return {"source": "SRC-025", "attribution": "IRS",
            "foundations": {"org_a": {"ein": "000000001", "filings": [filing]}}}


class Irs990Summary(unittest.TestCase):
    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())
        (self.dir / "entities.json").write_text(json.dumps({"org_a": {}, "org_b": {}}))
        (self.dir / "documents.json").write_text(json.dumps({"IRS990-000000001-202012": {}}))

    def check(self, data):
        (self.dir / "irs990_summary.json").write_text(json.dumps(data))
        return list(csd.problems(self.dir))

    def test_clean_ok(self):
        self.assertEqual(self.check(_summary()), [])

    def test_unlisted_filing_key_fails(self):
        p = self.check(_summary(extra={"officers": ["A Person"]}))
        self.assertEqual(len(p), 1)
        self.assertIn("'officers' not allowlisted", p[0])

    def test_unlisted_top_key_fails(self):
        d = _summary()
        d["filer_name"] = "X"
        p = self.check(d)
        self.assertEqual(len(p), 1)
        self.assertIn("'filer_name' not allowlisted", p[0])

    def test_recipient_not_an_entity_fails(self):
        # a name outside the graph (e.g. a 990-named person) never passes
        p = self.check(_summary(recipient="Some Person"))
        self.assertEqual(len(p), 1)
        self.assertIn("not an entity ID", p[0])

    def test_unregistered_document_fails(self):
        p = self.check(_summary(extra={"document_id": "IRS990-9-1"}))
        self.assertEqual(len(p), 1)
        self.assertIn("not in documents.json", p[0])

    def test_non_integer_amount_fails(self):
        p = self.check(_summary(extra={"revenue": "$10"}))
        self.assertEqual(len(p), 1)
        self.assertIn("integer", p[0])

    def test_committed_summary_passes_against_build(self):
        # the file build.sh copies, checked against the built site/data
        data = REPO / "site" / "data"
        if not (data / "entities.json").exists():
            self.skipTest("needs `just build`")
        for name in ("entities.json", "documents.json"):
            (self.dir / name).write_text((data / name).read_text(encoding="utf-8"))
        src = REPO / "scripts" / "irs990_summary.json"
        self.assertEqual(self.check(json.loads(src.read_text(encoding="utf-8"))), [])

class Allowlist(unittest.TestCase):
    def test_wikidata_script_reads_allowlist(self):
        self.assertEqual(wikidata_enrich.PERSON_PROPS, allowlist.wikidata_props("person"))
        self.assertEqual(wikidata_enrich.ORG_PROPS, allowlist.wikidata_props("organization"))
        self.assertEqual(wikidata_enrich.EXT_ID_PROPS, allowlist.wikidata_props("external_id"))

    def test_wikidata_query_uses_only_allowlisted_props(self):
        sent = []

        def fake_query(q):
            sent.append(q)
            return [
                {"entity": {"type": "uri", "value": "http://www.wikidata.org/entity/Q1"},
                 "prop": {"type": "uri", "value": "http://www.wikidata.org/prop/direct/P106"},
                 "val": {"type": "literal", "value": "lawyer"}},
                {"entity": {"type": "uri", "value": "http://www.wikidata.org/entity/Q1"},
                 "prop": {"type": "uri", "value": "http://www.wikidata.org/prop/direct/P968"},
                 "val": {"type": "literal", "value": "mailto:x@example.org"}},
            ]
        orig_q, orig_sleep = wikidata_enrich.sparql_query, wikidata_enrich.time.sleep
        wikidata_enrich.sparql_query, wikidata_enrich.time.sleep = fake_query, lambda _s: None
        try:
            out = wikidata_enrich.batch_enrich({"x": "Q1"})
        finally:
            wikidata_enrich.sparql_query, wikidata_enrich.time.sleep = orig_q, orig_sleep
        pids = set(sent[0].split("VALUES ?prop {")[1].split("}")[0].split())
        self.assertEqual(pids, {f"wdt:{p}" for p in allowlist.wikidata_props()})
        self.assertEqual(out, {"x": {"qid": "Q1", "properties": {"occupation": ["lawyer"]}}})

    def test_propublica_reads_allowlist(self):
        payload = {"organization": {"ein": 1, "name": "N", "officer_name": "secret"},
                   "filings_with_data": [{"tax_prd_yr": 2020, "pdf_url": "u"}]}
        orig = propublica_enrich.api_get
        propublica_enrich.api_get = lambda _url: payload
        try:
            d = propublica_enrich.get_org_detail("1")
        finally:
            propublica_enrich.api_get = orig
        self.assertEqual(set(d), set(allowlist.PROPUBLICA_ORG) | {"filings"})
        self.assertEqual(set(d["filings"][0]), set(allowlist.PROPUBLICA_FILING))

    def test_never_family_or_email(self):
        self.assertFalse(allowlist.wikidata_keys() & csd.FORBIDDEN_KEYS)
        self.assertFalse({"P451", "P26", "P22", "P25", "P40", "P3373", "P968"} & set(allowlist.wikidata_props()))

    def test_every_entry_has_reason(self):
        entries = [e for g in allowlist.WIKIDATA.values() for e in g.values()]
        entries += list(allowlist.PROPUBLICA_ORG.values()) + list(allowlist.PROPUBLICA_FILING.values())
        for d in (allowlist.IRS990_SUMMARY, allowlist.IRS990_FOUNDATION,
                  allowlist.IRS990_FILING, allowlist.IRS990_GRANT):
            entries += list(d.items())
        for key, reason in entries:
            with self.subTest(key=key):
                self.assertTrue(reason.strip())


FEC_DOC = {"doc_id": "FEC-2000-C00000001-someone", "doc_type": "financial_record",
           "description": "FEC individual contributions, 1999-2000 cycle: 2 contributions totalling "
                          "$2,000.00 from Some One to SOME COMMITTEE (C00000001), 1999-06-18 to "
                          "1999-08-16. FEC filing IDs: 12345, 1234567",
           "source": "FEC bulk data: contributions by individuals", "date": "1999-06-18",
           "year": 1999, "mentions": {"someone": True}}


class FecDocuments(unittest.TestCase):
    """FEC documents never carry contributor addresses (ticket 77)."""

    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())

    def check(self, doc):
        (self.dir / "documents.json").write_text(json.dumps({doc["doc_id"]: doc}))
        return list(csd.problems(self.dir))

    def test_clean_document_ok(self):
        # filing IDs are digit runs; a 5-digit one after "FEC filing IDs:" is not a ZIP
        self.assertEqual(self.check(dict(FEC_DOC)), [])

    def test_unlisted_key_fails(self):
        p = self.check(dict(FEC_DOC, notes="x"))
        self.assertEqual(len(p), 1)
        self.assertIn("'notes'", p[0])

    def test_address_keys_fail(self):
        for key in ("zip_code", "city", "employer", "contributor_street_1"):
            with self.subTest(key=key):
                p = self.check(dict(FEC_DOC, mentions={"someone": True, key: "x"}))
                self.assertTrue(any(repr(key) in x and "forbidden" in x for x in p), p)

    def test_zip_in_text_fails(self):
        p = self.check(dict(FEC_DOC, description="from Some One (10021) to SOME COMMITTEE"))
        self.assertEqual(len(p), 1)
        self.assertIn("ZIP", p[0])

    def test_street_in_text_fails(self):
        p = self.check(dict(FEC_DOC, source="9 East 71st Street"))
        self.assertTrue(any("street" in x for x in p), p)

    def test_sweep_writes_only_allowlisted_fields(self):
        import fec_sweep
        row = {"CMTE_ID": "C00000001", "TRANSACTION_DT": "06181999", "TRANSACTION_AMT": "1000",
               "FILE_NUM": "12345", "ZIP_CODE": "100210000", "CITY": "SOMEWHERE",
               "EMPLOYER": "SOME EMPLOYER", "OCCUPATION": "SOME JOB", "SUB_ID": "1", "cycle": 2000}
        docs, evidence, _ = fec_sweep.build({"someone": [row]}, {"someone": {"name": "Some One"}},
                                            {2000: {"C00000001": {"CMTE_NM": "SOME COMMITTEE"}}}, {})
        (doc_id, body), = docs.items()
        self.assertLessEqual(set(body) | {"doc_id"}, set(allowlist.FEC_DOCUMENT))
        text = json.dumps(body)
        for leak in ("10021", "SOMEWHERE", "SOME EMPLOYER", "SOME JOB"):
            self.assertNotIn(leak, text)
        self.assertEqual(self.check(dict(body, doc_id=doc_id)), [])
        self.assertEqual(evidence, {"someone": {doc_id}})

    def test_sweep_dedupe_rules(self):
        import collections
        import fec_sweep

        def row(sub, cmte, file_num, dt="05052017", amt="2700", tp="15", other="", memo=""):
            return {"SUB_ID": sub, "CMTE_ID": cmte, "FILE_NUM": file_num, "TRANSACTION_DT": dt,
                    "TRANSACTION_AMT": amt, "TRANSACTION_TP": tp, "OTHER_ID": other, "MEMO_TEXT": memo}
        rows = [row("1", "C1", "100"), row("2", "C1", "200"),            # one contribution, amended once
                row("3", "C1", "200", amt="2700"),                        # same filing: a second row (P and G)
                row("4", "CONDUIT", "300", dt="08212019", amt="5600", tp="24T", other="C2"),
                row("5", "C2", "400", dt="08212019", amt="5600", tp="15E"),  # recipient's own row
                row("6", "CONDUIT", "300", dt="09012019", amt="100", tp="24T", other="C3")]  # no recipient row
        stats = collections.Counter()
        out = fec_sweep.dedupe(rows, stats)
        self.assertEqual(sorted(r["SUB_ID"] for r in out), ["2", "3", "5", "6"])
        self.assertEqual(next(r for r in out if r["SUB_ID"] == "6")["CMTE_ID"], "C3")
        self.assertEqual(stats["superseded by an amended filing"], 1)
        self.assertEqual(stats["conduit pass-through counted at the final recipient"], 1)
        self.assertEqual(stats["conduit pass-through moved to the final recipient"], 1)

    def test_fec_entries_have_reasons(self):
        for reason in list(allowlist.FEC_DOCUMENT.values()) + list(allowlist.FEC_ROW.values()):
            self.assertTrue(reason.strip())
        self.assertFalse(set(allowlist.FEC_DOCUMENT) & allowlist.FEC_NEVER)


GLEIF_DOC = {"doc_id": "GLEIF-RR-AAAAAAAAAAAAAAAAAA00-BBBBBBBBBBBBBBBBBB00", "doc_type": "registry_record",
             "description": "GLEIF relationship record: Child Co (LEI AAAAAAAAAAAAAAAAAA00) is consolidated by "
                            "Parent Co (LEI BBBBBBBBBBBBBBBBBB00) as its direct parent; relationship status active",
             "source": "GLEIF Level 2 relationship record (accounting consolidation)",
             "url": "https://api.gleif.org/api/v1/lei-records/AAAAAAAAAAAAAAAAAA00/direct-parent-relationship",
             "notes": "Relationship type IS_DIRECTLY_CONSOLIDATED_BY.",
             "mentions": {"child": True, "parent": True}}


class GleifDocuments(unittest.TestCase):
    """GLEIF documents carry identifiers and relationship facts only (ticket 88)."""

    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())

    def check(self, doc):
        (self.dir / "documents.json").write_text(json.dumps({doc["doc_id"]: doc}))
        return list(csd.problems(self.dir))

    def test_clean_document_ok(self):
        self.assertEqual(self.check(dict(GLEIF_DOC)), [])

    def test_unlisted_key_fails(self):
        out = self.check(dict(GLEIF_DOC, legal_address="x"))
        self.assertTrue(any("not allowlisted for GLEIF" in p for p in out), out)

    def test_street_in_text_fails(self):
        out = self.check(dict(GLEIF_DOC, notes="registered at 200 West Street"))
        self.assertTrue(any("street-address-shaped" in p for p in out), out)

    def test_sweep_writes_only_allowlisted_fields(self):
        import gleif_sweep
        rel = {"child": "child", "parent": "parent", "child_lei": "AAAAAAAAAAAAAAAAAA00",
               "parent_lei": "BBBBBBBBBBBBBBBBBB00", "kinds": ["direct", "ultimate"],
               "attrs": {"relationship": {"type": "IS_DIRECTLY_CONSOLIDATED_BY", "status": "ACTIVE",
                                          "periods": [{"type": "RELATIONSHIP_PERIOD",
                                                       "startDate": "2020-01-01T00:00:00Z"}]},
                         "registration": {"status": "PUBLISHED", "corroborationLevel": "FULLY_CORROBORATED",
                                          "lastUpdateDate": "2026-01-01T00:00:00Z"}}}
        ents = {"child": {"name": "Child Co"}, "parent": {"name": "Parent Co"}}
        doc = gleif_sweep.document(rel, ents)
        self.assertLessEqual(set(doc) | {"doc_id"}, set(allowlist.GLEIF_DOCUMENT))
        self.assertEqual(self.check(dict(doc, doc_id="GLEIF-RR-AAAAAAAAAAAAAAAAAA00-BBBBBBBBBBBBBBBBBB00")), [])


CH_DOC = {"doc_id": "UKCH-00000001", "doc_type": "registry_record",
          "description": "Companies House register: SOME COMPANY PLC (company number 00000001), "
                         "Public Limited Company, status Active, incorporated 1900-01-01. "
                         "SIC: 64191 - Banks. Free Company Data Product snapshot 2026-12-10",
          "source": "Companies House Free Company Data Product",
          "url": "https://find-and-update.company-information.service.gov.uk/company/00000001",
          "date": "1900-01-01", "year": 1900, "mentions": {"some_company": True}}


class CompaniesHouseDocuments(unittest.TestCase):
    """Companies House documents carry no addresses or officer personal data (ticket 89)."""

    def setUp(self):
        self.dir = pathlib.Path(tempfile.mkdtemp())

    def check(self, doc):
        (self.dir / "documents.json").write_text(json.dumps({doc["doc_id"]: doc}))
        return list(csd.problems(self.dir))

    def test_clean_document_ok(self):
        self.assertEqual(self.check(dict(CH_DOC)), [])

    def test_unlisted_key_fails(self):
        p = self.check(dict(CH_DOC, notes="x"))
        self.assertEqual(len(p), 1)
        self.assertIn("'notes'", p[0])

    def test_officer_and_address_keys_fail(self):
        for key in ("date_of_birth", "nationality", "usual_residential_address",
                    "country_of_residence", "registered_office_address", "postal_code"):
            with self.subTest(key=key):
                p = self.check(dict(CH_DOC, mentions={"some_company": True, key: "x"}))
                self.assertTrue(any(repr(key) in x and "forbidden" in x for x in p), p)

    def test_postcode_in_text_fails(self):
        p = self.check(dict(CH_DOC, source="registered at SW1A 2AA"))
        self.assertEqual(len(p), 1)
        self.assertIn("postcode", p[0])

    def test_sweep_document_is_allowlisted_and_drops_address(self):
        import companies_house_sweep as ch
        row = {"CompanyName": "SOME COMPANY PLC", "CompanyNumber": "00000001",
               "CompanyCategory": "Public Limited Company", "CompanyStatus": "Active",
               "CountryOfOrigin": "United Kingdom", "DissolutionDate": "",
               "IncorporationDate": "01/01/1900", "SICCode.SicText_1": "64191 - Banks",
               "SICCode.SicText_2": "", "SICCode.SicText_3": "", "SICCode.SicText_4": "",
               "previous": [], "RegAddress.PostCode": "SW1A 2AA"}
        body = ch.document("some_company", row, "2026-12-10")
        self.assertLessEqual(set(body) | {"doc_id"}, set(allowlist.CH_DOCUMENT))
        self.assertNotIn("SW1A", json.dumps(body))
        self.assertEqual(self.check(dict(body, doc_id=ch.doc_id(row))), [])

    def test_sweep_match_needs_wikidata_and_name(self):
        import companies_house_sweep as ch
        def row(num, name):
            return {"CompanyName": name, "CompanyNumber": num, "CompanyStatus": "Active",
                    "IncorporationDate": "01/01/1900", "previous": []}
        ents = {"acme": {"name": "Acme", "@type": {"Organization": True},
                         "external_ids": {"wikidata": "Q1"}},
                "namesake": {"name": "Namesake", "@type": {"Organization": True}}}
        wds = {"Q1": {"p2622": ["1", "2"], "uk": True}}
        rows = [row("1", "ACME PLC"), row("2", "ACME BANK PLC"), row("3", "NAMESAKE LIMITED")]
        accepted, review, stats = ch.match(ents, wds, rows)
        self.assertEqual({k: v["CompanyNumber"] for k, v in accepted.items()}, {"acme": "1"})
        self.assertEqual(sorted((r["entity"], r["company_number"]) for r in review),
                         [("acme", "2"), ("namesake", "3")])
        self.assertEqual(stats, {"orgs": 2, "uk_linked": 1})

    def test_sweep_group_suffix_only_with_wikidata(self):
        import companies_house_sweep as ch
        def row(num, name):
            return {"CompanyName": name, "CompanyNumber": num, "CompanyStatus": "Active",
                    "IncorporationDate": "01/01/1959", "previous": []}
        ents = {"hsbc": {"name": "HSBC", "@type": {"Organization": True},
                         "external_ids": {"wikidata": "Q1"}},
                "barclays": {"name": "Barclays", "@type": {"Organization": True},
                             "external_ids": {"wikidata": "Q2"}},
                "acme": {"name": "Acme", "@type": {"Organization": True}}}
        wds = {"Q1": {"p2622": ["1"], "uk": True}, "Q2": {"p2622": ["2", "3"], "uk": True}}
        rows = [row("1", "HSBC HOLDINGS PLC"), row("2", "BARCLAYS PLC"),
                row("3", "BARCLAYS BANK PLC"), row("4", "ACME GROUP LIMITED")]
        accepted, review, _ = ch.match(ents, wds, rows)
        self.assertEqual({k: v["CompanyNumber"] for k, v in accepted.items()},
                         {"hsbc": "1", "barclays": "2"})
        self.assertEqual(sorted((r["entity"], r["company_number"]) for r in review),
                         [("barclays", "3")])

    def test_ch_entries_have_reasons(self):
        for reason in allowlist.CH_DOCUMENT.values():
            self.assertTrue(reason.strip())
        self.assertFalse(set(allowlist.CH_DOCUMENT) & allowlist.CH_NEVER)


if __name__ == "__main__":
    unittest.main()
