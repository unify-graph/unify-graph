"""Negative tests for the schema (tickets 35, 37): cd scripts && python3 -m unittest test_schema

validate.cue unifies the real data with #Network, and #Entity, #Document,
#Flow and #Event are closed, so bad data must fail `cue vet`. Each test copies the package to a temp
dir, adds one small file with a planted mistake, and expects vet to fail with
the matching error. A positive control checks the untouched copy passes.
(Not named *_test.cue: the CUE loader skips those.)
"""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _docs  # noqa: E402

REPO = _docs.REPO_ROOT
PLANT = "zz_schema_negative.cue"


class Schema(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.repo = Path(tempfile.mkdtemp(prefix="test_schema-"))
        for p in REPO.glob("*.cue"):
            shutil.copy2(p, cls.repo / p.name)
        shutil.copytree(REPO / "cue.mod", cls.repo / "cue.mod", symlinks=True)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.repo)

    def vet(self, plant=None):
        target = self.repo / PLANT
        if plant is None:
            target.unlink(missing_ok=True)
        else:
            target.write_text("package creeps\n\n" + plant + "\n")
            self.addCleanup(target.unlink, missing_ok=True)
        return subprocess.run(_docs._cue_cmd() + ["vet", "./..."], cwd=self.repo,
                              capture_output=True, text=True)

    def assert_rejected(self, plant, *expect):
        out = self.vet(plant)
        self.assertNotEqual(out.returncode, 0, f"cue vet accepted: {plant}")
        for e in expect:
            self.assertIn(e, out.stderr)

    def test_real_data_passes(self):
        out = self.vet()
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_wrong_id(self):
        self.assert_rejected('entities: acosta: id: "alex_acosta"',
                             "_network.entities.acosta.id: conflicting values")

    def test_unknown_type(self):
        self.assert_rejected('entities: acosta: "@type": Wizard: true',
                             '_network.entities.acosta."@type".Wizard: field not allowed')

    def test_unknown_field(self):
        self.assert_rejected('entities: acosta: favourite_colour: "blue"',
                             "_network.entities.acosta.favourite_colour: field not allowed")

    def test_misspelt_field(self):
        self.assert_rejected('entities: acosta: nationalty: "United States"',
                             "_network.entities.acosta.nationalty: field not allowed")

    def test_misspelt_overlay_key(self):
        self.assert_rejected('entities: acosta: external_ids: wikidat: "Q7273452"',
                             "_network.entities.acosta.external_ids.wikidat: field not allowed")

    def test_bad_date(self):
        # acosta has no death_date, so only #Date can reject this.
        self.assert_rejected('entities: acosta: death_date: "16 Jan 2069"',
                             "_network.entities.acosta.death_date: invalid value")

    # Ticket 37: documents, flows and events. Keys are hand-written entries
    # (documents.cue, flows.cue, temporal.cue), not generator output.
    DOC = 'documents: "EFTA00027289"'
    FLOW = "flows: black_to_epstein"
    EVENT = "events: dalton_teaching"

    def test_document_unknown_field(self):
        self.assert_rejected(self.DOC + ': favourite_colour: "blue"',
                             "_network.documents.EFTA00027289.favourite_colour: field not allowed")

    def test_document_misspelt_field(self):
        self.assert_rejected(self.DOC + ': summry: "x"',
                             "_network.documents.EFTA00027289.summry: field not allowed")

    def test_document_misspelt_mirror_field(self):
        self.assert_rejected(self.DOC + ': mirror: shaa256: "x"',
                             "_network.documents.EFTA00027289.mirror.shaa256: field not allowed")

    def test_document_wrong_doc_id(self):
        self.assert_rejected(self.DOC + ': doc_id: "EFTA00000000"',
                             "_network.documents.EFTA00027289.doc_id: conflicting values")

    def test_flow_unknown_field(self):
        self.assert_rejected(self.FLOW + ': favourite_colour: "blue"',
                             "_network.flows.black_to_epstein.favourite_colour: field not allowed")

    def test_flow_misspelt_field(self):
        self.assert_rejected(self.FLOW + ': ammount: "$1"',
                             "_network.flows.black_to_epstein.ammount: field not allowed")

    def test_flow_wrong_id(self):
        self.assert_rejected(self.FLOW + ': id: "epstein_to_black"',
                             "_network.flows.black_to_epstein.id: conflicting values")

    def test_event_unknown_field(self):
        self.assert_rejected(self.EVENT + ': favourite_colour: "blue"',
                             "_network.events.dalton_teaching.favourite_colour: field not allowed")

    def test_event_misspelt_field(self):
        self.assert_rejected(self.EVENT + ": entites: {}",
                             "_network.events.dalton_teaching.entites: field not allowed")

    # Ticket 47: dates as #Date, periods as #Period, closed #ConnectionDetail.
    CONN = "entities: bill_clinton: connection_details: epstein"

    def test_document_bad_date(self):
        self.assert_rejected(self.DOC + ': date: "16 Jan 2069"',
                             "_network.documents.EFTA00027289.date: invalid value")

    def test_flow_bad_date(self):
        self.assert_rejected(self.FLOW + ': date: "16 Jan 2069"',
                             "_network.flows.black_to_epstein.date: invalid value")

    # The period tests use entries that set no period of their own (a plant on
    # one that does conflicts with that value before #Period is checked).
    def test_flow_bad_period(self):
        self.assert_rejected('flows: thiel_to_valar: period: "2000 to 2015"',
                             "_network.flows.thiel_to_valar.period: invalid value")

    def test_event_bad_date(self):
        # A new probe event: dalton_teaching sets a date, and a plant there
        # would conflict with it before #Date is checked.
        self.assert_rejected('events: zz_probe: {date: "16 Jan 2069", description: "x", '
                             'entities: {}, evidence: {}}',
                             "_network.events.zz_probe.date: invalid value")

    def test_connection_detail_unknown_field(self):
        self.assert_rejected(self.CONN + ': favourite_colour: "blue"',
                             "_network.entities.bill_clinton.connection_details.epstein"
                             ".favourite_colour: field not allowed")

    def test_connection_detail_misspelt_field(self):
        self.assert_rejected(self.CONN + ': confidance: "high"',
                             "_network.entities.bill_clinton.connection_details.epstein"
                             ".confidance: field not allowed")

    def test_connection_detail_bad_period(self):
        self.assert_rejected('entities: bill_clinton: connection_details: maxwell: period: "early 2000s"',
                             "_network.entities.bill_clinton.connection_details.maxwell"
                             ".period: invalid value")

    def test_event_wrong_id(self):
        # temporal.cue writes `id` explicitly, so the conflict is with the key.
        self.assert_rejected(self.EVENT + ': id: "dalton_hired"',
                             "_network.events.dalton_teaching.id: conflicting values")


class KbSource(unittest.TestCase):
    """.kb #Source: an unknown field must fail kb-vet (-c=false) even when the
    source leaves out `status` (the gap the CUE v0.18 review found)."""
    BASE = ('id: "SRC-999", file: "x", format: "json", origin: "x", role: ["evidence"], licence: "x", '
            'exempt: "deferred", exempt_reason: "probe"')
    BARE = 'id: "SRC-999", file: "x", format: "json", origin: "x", role: ["evidence"], licence: "x"'

    @classmethod
    def setUpClass(cls):
        cls.kb = Path(tempfile.mkdtemp(prefix="test_schema_kb-")) / "kb"
        shutil.copytree(REPO / ".kb", cls.kb, symlinks=True)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.kb.parent)

    def vet(self, fields):
        target = self.kb / PLANT
        target.write_text("package kb\n\n_sources: zzprobe: {" + fields + "}\n")
        self.addCleanup(target.unlink, missing_ok=True)
        return subprocess.run(_docs._cue_cmd() + ["vet", "-c=false", "."], cwd=self.kb,
                              capture_output=True, text=True)

    def test_valid_source_passes(self):
        out = self.vet(self.BASE + ', status: "active"')
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_unknown_field_without_status(self):
        out = self.vet(self.BASE + ", bogus_field: 1")
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_sources.zzprobe.bogus_field: field not allowed", out.stderr)

    def test_misspelt_field_with_status(self):
        out = self.vet(self.BASE + ', status: "active", licnce: "y"')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_sources.zzprobe.licnce: field not allowed", out.stderr)

    # ticket 49: an active source names script and overlays unless exempt says why
    def test_script_and_overlays_pass(self):
        out = self.vet(self.BARE + ', status: "active", script: "scripts/x.py", overlays: ["x.cue"]')
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_active_without_script_fails(self):
        out = self.vet(self.BARE + ', status: "active"')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_source_gaps.zzprobe.script: field not allowed", out.stderr)
        self.assertIn("_source_gaps.zzprobe.overlays: field not allowed", out.stderr)

    def test_default_status_without_script_fails(self):
        out = self.vet(self.BARE + ', overlays: ["x.cue"]')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_source_gaps.zzprobe.script: field not allowed", out.stderr)

    def test_defunct_without_script_passes(self):
        out = self.vet(self.BARE + ', status: "defunct", snapshots: ["s"], last_verified: "2026-01-01"')
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_exempt_without_reason_fails(self):
        out = self.vet(self.BARE + ', exempt: "deferred"')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_source_gaps.zzprobe.exempt_reason: field not allowed", out.stderr)

    def test_hand_curated_without_curated_fails(self):
        out = self.vet(self.BARE + ', exempt: "hand-curated", exempt_reason: "r"')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_source_gaps.zzprobe.curated: field not allowed", out.stderr)

    # ticket 100: a vendored display file (the map's land outline) is a source
    # with the display role and no overlay
    DISPLAY = 'id: "SRC-999", file: "x", format: "json", origin: "x", licence: "x", status: "active"'

    def test_display_role_without_overlay_passes(self):
        out = self.vet(self.DISPLAY + ', role: ["display"], exempt: "no-overlay", exempt_reason: "r"')
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_unknown_role_fails(self):
        out = self.vet(self.DISPLAY + ', role: ["decoration"], exempt: "no-overlay", exempt_reason: "r"')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_sources.zzprobe.role.0", out.stderr)

    def test_display_role_without_exemption_fails(self):
        out = self.vet(self.DISPLAY + ', role: ["display"]')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_source_gaps.zzprobe.script: field not allowed", out.stderr)

    def test_unknown_exemption_fails(self):
        out = self.vet(self.BARE + ', exempt: "lazy", exempt_reason: "r"')
        self.assertNotEqual(out.returncode, 0)


class KbPrivacy(unittest.TestCase):
    """.kb candidates and privacy allowlist (ticket 39): a plain sweep-raised
    name needs public_basis (ADR-011), a hashed record carries no name, and an
    allowlist entry must name a committed hashed record with a reason."""
    REC = 'status: "pending", nominated_by: "sweep", extractions: {}, last_seen: "2026-12-09"'
    FAKE_HASH = "sha256:" + "f" * 64

    @classmethod
    def setUpClass(cls):
        cls.kb = Path(tempfile.mkdtemp(prefix="test_schema_kbp-")) / "kb"
        shutil.copytree(REPO / ".kb", cls.kb, symlinks=True)
        (cls.kb / "candidates.local.cue").unlink(missing_ok=True)

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.kb.parent)

    def vet(self, plant):
        target = self.kb / PLANT
        target.write_text("package kb\n\n" + plant + "\n")
        self.addCleanup(target.unlink, missing_ok=True)
        return subprocess.run(_docs._cue_cmd() + ["vet", "-c=false", "."], cwd=self.kb,
                              capture_output=True, text=True)

    def test_plain_sweep_name_with_basis_passes(self):
        out = self.vet('candidates: zz_probe: {name: "Zz Probe", public_basis: "human_verified", '
                       + self.REC + "}")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_plain_sweep_name_without_basis_fails(self):
        out = self.vet('candidates: zz_probe: {name: "Zz Probe", ' + self.REC + "}")
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("candidates.zz_probe._basisPresent", out.stderr)

    def test_plain_human_nomination_without_basis_passes(self):
        # ADR-008 human nominations are exempt (ticket 39 kept the sweep-only rule).
        out = self.vet('candidates: zz_probe: {name: "Zz Probe", '
                       + self.REC.replace('"sweep"', '"human"') + "}")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_allowlist_protected_record_fails(self):
        h = self.FAKE_HASH
        rec = (f'candidates: "{h}": {{key_hash: "{h}", status: "excluded", reason: "minor", '
               'excluded_class: "minor", nominated_by: "sweep", extractions: {}, last_seen: "2026-12-09"}\n')
        self.assertEqual(self.vet(rec).returncode, 0)
        out = self.vet(rec + f'privacyAllowlist: "{h}": reason: "x"')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_unprotected", out.stderr)

    def test_hashed_record_with_name_fails(self):
        h = self.FAKE_HASH
        out = self.vet(f'candidates: "{h}": {{key_hash: "{h}", name: "Zz Probe", ' + self.REC + "}")
        self.assertNotEqual(out.returncode, 0)

    def test_allowlist_unknown_hash_fails(self):
        out = self.vet(f'privacyAllowlist: "{self.FAKE_HASH}": reason: "x"')
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("_privacyAllowlistCheck", out.stderr)

    def test_allowlist_hashed_record_passes_and_needs_reason(self):
        h = self.FAKE_HASH
        rec = f'candidates: "{h}": {{key_hash: "{h}", ' + self.REC + "}\n"
        out = self.vet(rec + f'privacyAllowlist: "{h}": reason: "fake approval"')
        self.assertEqual(out.returncode, 0, out.stderr)
        out = self.vet(rec + f'privacyAllowlist: "{h}": reason: ""')
        self.assertNotEqual(out.returncode, 0)

    # ticket 57: a fuzzy entity match is flagged; a hashed record carries only the hash
    def test_hashed_record_with_hashed_duplicate_pointer_passes(self):
        h = self.FAKE_HASH
        out = self.vet(f'candidates: "{h}": {{key_hash: "{h}", possible_duplicate_of: "sha256:{"e" * 64}", '
                       + self.REC + "}")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_hashed_record_with_plain_duplicate_pointer_fails(self):
        h = self.FAKE_HASH
        out = self.vet(f'candidates: "{h}": {{key_hash: "{h}", possible_duplicate_of: "zz_entity", '
                       + self.REC + "}")
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("possible_duplicate_of", out.stderr)

    def test_plain_record_with_entity_id_pointer_passes(self):
        out = self.vet('candidates: zz_probe: {name: "Zz Probe", public_basis: "human_verified", '
                       'possible_duplicate_of: "zz_entity", ' + self.REC + "}")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_plain_record_with_bad_pointer_fails(self):
        out = self.vet('candidates: zz_probe: {name: "Zz Probe", public_basis: "human_verified", '
                       'possible_duplicate_of: "Zz Entity", ' + self.REC + "}")
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("possible_duplicate_of", out.stderr)

    def test_hashed_record_with_hashed_kept_apart_passes(self):
        h = self.FAKE_HASH
        out = self.vet(f'candidates: "{h}": {{key_hash: "{h}", kept_apart_from: ["sha256:{"e" * 64}"], '
                       + self.REC + "}")
        self.assertEqual(out.returncode, 0, out.stderr)

    def test_hashed_record_with_plain_kept_apart_fails(self):
        h = self.FAKE_HASH
        out = self.vet(f'candidates: "{h}": {{key_hash: "{h}", kept_apart_from: ["zz_entity"], '
                       + self.REC + "}")
        self.assertNotEqual(out.returncode, 0)
        self.assertIn("kept_apart_from", out.stderr)

    def test_allowlist_plain_record_fails(self):
        out = self.vet('candidates: zz_probe: {name: "Zz Probe", public_basis: "human_verified", '
                       + self.REC + '}\nprivacyAllowlist: zz_probe: reason: "x"')
        self.assertNotEqual(out.returncode, 0)


if __name__ == "__main__":
    unittest.main()
