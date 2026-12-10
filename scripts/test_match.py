"""Matcher guards shared by the sweeps (ticket 36):
cd scripts && python3 -m unittest test_match

Synthetic text only. The names are public figures already in the graph.
"""
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _doj_ocr  # noqa: E402
import _match  # noqa: E402
import candidate_sweep as cs  # noqa: E402
import house_oversight_sweep as hos  # noqa: E402


def found(text, name):
    """The full name occurs in text (document corroboration, ADR-011)."""
    return cs.TokenIndex(text).has(_match.normalize(name).split())


class UnicodeDashes(unittest.TestCase):
    """Ticket 79: an em or en dash separates words, like an ASCII hyphen."""

    def test_em_dash_separates(self):
        self.assertEqual(_match.normalize("Giuffre—a plaintiff"), "giuffre a plaintiff")

    def test_en_dash_separates(self):
        self.assertEqual(_match.normalize("Andersson–Dubin"), "andersson dubin")

    def test_same_as_ascii_hyphen(self):
        self.assertEqual(_match.normalize("Mountbatten—Windsor"),
                         _match.normalize("Mountbatten-Windsor"))

    def test_name_before_em_dash_is_found_in_text(self):
        self.assertTrue(found("The plaintiff, Virginia Giuffre—a minor at the time—sued.",
                              "Virginia Giuffre"))

    def test_curly_apostrophe_still_dropped(self):
        self.assertEqual(_match.normalize("O’Neil"), "oneil")

    def test_diacritics_still_folded(self):
        self.assertEqual(_match.normalize("Boris Nikolić"), "boris nikolic")


class OrganisationHeadWord(unittest.TestCase):
    def test_name_inside_foundation_name_is_a_miss(self):
        self.assertFalse(found("a grant from the Bill and Melinda Gates Foundation.", "Melinda Gates"))

    def test_name_followed_by_a_verb_is_a_hit(self):
        self.assertTrue(found("Melinda Gates said she had never met him.", "Melinda Gates"))

    def test_possessive_before_head_word_is_a_hit(self):
        # "Epstein's bank accounts" names the person; the 's is not dropped silently
        self.assertTrue(found("Jeffrey Epstein's bank accounts were closed.", "Jeffrey Epstein"))
        self.assertTrue(found("Melinda Gates’s foundation work", "Melinda Gates"))

    def test_jr_guard_unchanged(self):
        self.assertFalse(found("Donald Trump Jr. spoke.", "Donald Trump"))
        self.assertTrue(found("Donald Trump Jr. spoke.", "Donald Trump Jr"))

    def test_organisation_name_ending_in_head_word_still_matches(self):
        self.assertTrue(found("the Clinton Foundation Trust", "Clinton Foundation"))

    def test_doj_ocr_scan_has_the_same_guard(self):
        rows = [("EFTA00000001", "Bill and Melinda Gates Foundation grant", None, False),
                ("EFTA00000002", "Melinda Gates said", None, False)]
        res = _doj_ocr.scan_rows(rows, {"k": [["melinda", "gates"]]})
        self.assertEqual(res.hits, {"k": "EFTA00000002"})


ENTS = {
    "melinda": {"name": "Melinda French Gates", "aliases": ["Melinda Gates"],
                "@type": {"Person": True}},
    "dimon": {"name": "Jamie Dimon", "@type": {"Person": True}},
    "barclays": {"name": "Barclays", "@type": {"Organization": True}},
}


def mentions(text):
    exact, _ = hos.match_text(text, ENTS, hos.entity_tokens(ENTS), fuzzy=False)
    return set(exact)


class OversightMentions(unittest.TestCase):
    def test_alias_inside_foundation_name_is_not_a_mention(self):
        self.assertNotIn("melinda", mentions("a grant from the Bill and Melinda Gates Foundation."))

    def test_alias_on_its_own_is_a_mention(self):
        self.assertIn("melinda", mentions("Melinda Gates said she had never met him."))

    def test_possessive_before_head_word_is_a_mention(self):
        self.assertIn("melinda", mentions("Melinda Gates's foundation work"))

    def test_organisation_entity_before_head_word_still_matches(self):
        # the guard is for a person's name: "Barclays Bank" names Barclays
        self.assertIn("barclays", mentions("an account at Barclays Bank"))

    def test_honorific_and_bare_name_are_one_mention_not_a_tie(self):
        # mid-text: normalize() only strips an honorific at the start of its input
        self.assertIn("dimon", mentions("Q. Did Mr. Jamie Dimon call? A. Jamie Dimon wrote."))


if __name__ == "__main__":
    unittest.main()
