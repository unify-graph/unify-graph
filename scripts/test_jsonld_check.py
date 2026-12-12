"""Tests for scripts/jsonld_check.py (ticket 75): cd scripts && python3 -m unittest test_jsonld_check"""
import json
import pathlib
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import jsonld_check as jc  # noqa: E402

# A tiny hand-made table, so the rule tests don't depend on the pinned extract.
TABLE = {
    "classes": {
        "Thing": ["Thing"],
        "CreativeWork": ["CreativeWork", "Thing"],
        "DigitalDocument": ["DigitalDocument", "CreativeWork", "Thing"],
        "MediaObject": ["MediaObject", "CreativeWork", "Thing"],
        "Action": ["Action", "Thing"],
        "MoneyTransfer": ["MoneyTransfer", "TransferAction", "Action", "Thing"],
        "PayAction": ["PayAction", "TradeAction", "Action", "Thing"],
        "Person": ["Person", "Thing"],
    },
    "properties": {
        "name": ["Thing"],
        "archivedAt": ["CreativeWork"],
        "encoding": ["CreativeWork"],
        "contentUrl": ["MediaObject"],
        "sha256": ["MediaObject"],
        "agent": ["Action"],
        "participant": ["Action"],
        "recipient": ["PayAction"],
        "amount": ["MoneyTransfer"],
        "jobTitle": ["Person"],
    },
}

SDO = {"@vocab": "https://schema.org/"}


def check(doc, ctx=None):
    return jc.check_document(doc, TABLE, context=ctx)


class Rules(unittest.TestCase):
    def test_property_off_domain_fails(self):
        p = check({"@context": SDO, "@type": "MoneyTransfer", "recipient": {"name": "x"}})
        self.assertTrue(any("recipient" in x and "MoneyTransfer" in x for x in p), p)

    def test_sha256_on_document_fails(self):
        p = check({"@context": SDO, "@type": "DigitalDocument", "sha256": "ab"})
        self.assertTrue(any("sha256" in x for x in p), p)

    def test_subclass_chain_passes(self):
        doc = {"@context": SDO, "@type": "DigitalDocument", "archivedAt": "https://a/b",
               "encoding": {"@type": "MediaObject", "contentUrl": "https://a/c", "sha256": "ab"}}
        self.assertEqual(check(doc), [])

    def test_untyped_node_is_thing(self):
        self.assertEqual(check({"@context": SDO, "name": "x"}), [])
        p = check({"@context": SDO, "jobTitle": "x"})
        self.assertTrue(any("jobTitle" in x for x in p), p)

    def test_any_type_qualifies(self):
        doc = {"@context": SDO, "@type": ["Person", "DigitalDocument"], "jobTitle": "x", "archivedAt": "u"}
        self.assertEqual(check(doc), [])

    def test_unknown_property_and_class_fail(self):
        p = check({"@context": SDO, "@type": "Spaceship", "warpFactor": 9})
        self.assertTrue(any("Spaceship" in x for x in p), p)
        self.assertTrue(any("warpFactor" in x for x in p), p)

    def test_local_and_other_vocabularies_skipped(self):
        ctx = {"@vocab": "https://unify-graph.github.io/schema/", "schema": "https://schema.org/",
               "dcterms": "http://purl.org/dc/terms/", "date": "dcterms:date"}
        self.assertEqual(check({"@context": ctx, "degree": 3, "date": "2001"}), [])

    def test_alias_and_term_mapping(self):
        ctx = {"@vocab": "https://unify-graph.github.io/schema/", "schema": "https://schema.org/",
               "types": "@type", "id": "@id", "Person": "schema:Person",
               "Doc": "schema:DigitalDocument", "role": "schema:jobTitle"}
        self.assertEqual(check({"@context": ctx, "id": "a", "types": ["Person"], "role": "x"}), [])
        p = check({"@context": ctx, "id": "a", "types": ["Doc"], "role": "x"})
        self.assertTrue(any("jobTitle" in x for x in p), p)

    def test_scoped_context_applies_to_nested_nodes(self):
        ctx = {"@version": 1.1, "@vocab": "https://unify-graph.github.io/schema/",
               "schema": "https://schema.org/",
               "links": {"@context": {"source": "schema:jobTitle"}}}
        p = check({"@context": ctx, "links": [{"source": "a"}]})
        self.assertTrue(any("jobTitle" in x for x in p), p)

    def test_graph_nodes_are_checked(self):
        p = check({"@context": SDO, "@graph": [{"@type": "MoneyTransfer", "recipient": {"@id": "x"}}]})
        self.assertTrue(any("@graph[0].recipient" in x for x in p), p)

    def test_context_terms_must_be_in_table(self):
        ctx = {"schema": "https://schema.org/", "Person": "schema:Person", "x": "schema:warpFactor"}
        p = jc.check_context_terms(ctx, TABLE)
        self.assertEqual(len(p), 1, p)
        self.assertIn("warpFactor", p[0])


class PinnedTable(unittest.TestCase):
    """The committed extract carries the three findings ticket 75 applies."""

    @classmethod
    def setUpClass(cls):
        cls.t = jc.load_table()

    def test_metadata_records_origin(self):
        meta = self.t["source"]
        self.assertIn("schemaorg-current-https.jsonld", meta["url"])
        self.assertRegex(meta["sha256"], r"^[0-9a-f]{64}$")

    def test_recipient_not_on_money_transfer(self):
        self.assertFalse(jc.in_domain(self.t, ["MoneyTransfer"], "recipient"))
        self.assertTrue(jc.in_domain(self.t, ["DonateAction"], "recipient"))
        self.assertTrue(jc.in_domain(self.t, ["PayAction"], "recipient"))

    def test_sha256_only_on_media_object(self):
        self.assertFalse(jc.in_domain(self.t, ["DigitalDocument"], "sha256"))
        self.assertTrue(jc.in_domain(self.t, ["MediaObject"], "sha256"))

    def test_archived_at_on_documents(self):
        self.assertTrue(jc.in_domain(self.t, ["DigitalDocument"], "archivedAt"))
        self.assertTrue(jc.in_domain(self.t, ["Report"], "archivedAt"))


class Context(unittest.TestCase):
    """The committed site/data/context.jsonld: recommendations 1-6 of docs/SCHEMA-ORG.md."""

    @classmethod
    def setUpClass(cls):
        cls.raw = json.loads(jc.CONTEXT.read_text(encoding="utf-8"))["@context"]
        cls.ctx = jc.Context(cls.raw)

    def test_terms_in_pinned_table(self):
        self.assertEqual(jc.check_context_terms(self.raw, jc.load_table()), [])

    def test_id_and_types_are_aliased(self):
        self.assertEqual(self.ctx.expand("id"), "@id")
        self.assertEqual(self.ctx.expand("types"), "@type")

    def test_link_endpoints_are_not_dcterms_source(self):
        links = self.ctx.child("links")
        self.assertFalse(links.expand("source").startswith("http://purl.org/dc/terms/"))
        self.assertFalse(links.expand("target").startswith("http://purl.org/dc/terms/"))

    def test_government_official_is_a_person(self):
        self.assertEqual(self.ctx.expand("GovernmentOfficial", vocab=True), "https://schema.org/Person")
        self.assertNotIn("opencorporates", self.raw)

    def test_mappings(self):
        self.assertEqual(self.ctx.expand("evidence"), "https://schema.org/subjectOf")
        self.assertEqual(self.ctx.expand("aliases"), "https://schema.org/alternateName")
        self.assertEqual(self.ctx.expand("birth_date"), "https://schema.org/birthDate")
        self.assertFalse(self.ctx.expand("mention_count").startswith("https://schema.org/"))

    def test_wikidata_values_expand_to_entity_iris(self):
        d = self.raw["wikidata"]
        self.assertEqual(d["@type"], "@vocab")
        self.assertEqual(d["@context"]["@vocab"], "http://www.wikidata.org/entity/")


if __name__ == "__main__":
    unittest.main()
