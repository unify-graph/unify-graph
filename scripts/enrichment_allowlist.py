"""Reviewed allowlists for the enrichment scripts (ticket 72).

Each enrichment script fetches only the properties listed here, and
scripts/check_site_data.py fails `just check` when a published enrichment file
holds a key not listed here. Adding a property means editing this file, so the
change shows up as a reviewable diff. Every entry carries a one-line reason.

Never add: family members (Wikidata P451 partner, P26 spouse, P22 father,
P25 mother, P40 child, P3373 sibling) or email (P968). Privacy, maintainer
decision 2026-12-10; check_site_data.FORBIDDEN_KEYS also rejects them.
"""

# --- Wikidata (scripts/wikidata_enrich.py -> scripts/wikidata_enriched.json,
# copied to site/data/wikidata_enriched.json by build.sh, published) ---
# {group: {PID: (output key, reason)}}. Groups only organise the list; every
# property is queried for every entity.
WIKIDATA = {
    "person": {
        "P69": ("educated_at", "institutional ties between people in the graph"),
        "P108": ("employer", "institutional ties between people and organisations"),
        "P39": ("position_held", "public offices that make a person notable"),
        "P463": ("member_of", "memberships that link people to organisations"),
        "P551": ("residence", "places that overlap with properties in the graph"),
        "P27": ("citizenship", "nationality shown on the entity card"),
        "P106": ("occupation", "identifies the person's public role"),
        "P1399": ("convicted_of", "criminal convictions on the public record"),
        "P509": ("cause_of_death", "context for deceased persons in the graph"),
        "P119": ("place_of_burial", "disambiguates deceased persons"),
        "P569": ("date_of_birth", "disambiguates people with the same name"),
        "P570": ("date_of_death", "marks deceased persons"),
        "P742": ("pseudonym", "aliases for matching names across sources"),
    },
    "organization": {
        "P112": ("founded_by", "links organisations to people in the graph"),
        "P127": ("owned_by", "ownership links between entities"),
        "P159": ("headquarters", "locates the organisation"),
        "P17": ("country", "jurisdiction of the organisation"),
        "P571": ("inception", "founding date, for timelines"),
        "P576": ("dissolved", "dissolution date, for timelines"),
        "P169": ("ceo", "links organisations to people in the graph"),
        "P749": ("parent_org", "corporate structure"),
        "P355": ("subsidiary", "corporate structure"),
        "P452": ("industry", "classifies the organisation"),
    },
    "external_id": {
        "P214": ("viaf", "authority-file identifier for cross-referencing"),
        "P244": ("loc_authority", "Library of Congress identifier for cross-referencing"),
        "P227": ("gnd", "German National Library identifier for cross-referencing"),
        "P345": ("imdb", "IMDb identifier for cross-referencing"),
        "P646": ("freebase", "Freebase identifier for cross-referencing"),
        "P535": ("find_a_grave", "Find a Grave identifier for deceased persons"),
        "P1566": ("geonames", "GeoNames identifier for places"),
        "P213": ("isni", "ISNI identifier for cross-referencing"),
    },
}

# Keys of one entity record in wikidata_enriched.json (besides the property names).
WIKIDATA_RECORD_KEYS = frozenset({"qid", "properties"})

# --- ProPublica Nonprofit Explorer (scripts/propublica_enrich.py ->
# scripts/propublica_enriched.json). Internal only, never published (SRC-024);
# check_site_data fails if the file appears in site/data. ---
# {output key: (API field, reason)}
PROPUBLICA_ORG = {
    "ein": ("ein", "the identifier the site links to Nonprofit Explorer with"),
    "name": ("name", "confirms the match against the graph entity"),
    "city": ("city", "disambiguates organisations with similar names"),
    "state": ("state", "disambiguates organisations with similar names"),
    "ntee_code": ("ntee_code", "nonprofit category"),
    "total_revenue": ("income_amount", "scale of the foundation"),
    "total_assets": ("asset_amount", "scale of the foundation"),
}
PROPUBLICA_FILING = {
    "tax_period": ("tax_prd_yr", "year of the 990 filing"),
    "revenue": ("totrevenue", "revenue for that year"),
    "assets": ("totassetsend", "assets at year end"),
    "expenses": ("totfuncexpns", "expenses for that year"),
}


def wikidata_props(group=None):
    """{PID: output key} for one group, or for all groups when group is None."""
    groups = [WIKIDATA[group]] if group else WIKIDATA.values()
    return {pid: key for g in groups for pid, (key, _reason) in g.items()}


def wikidata_keys():
    """Every property name allowed under "properties" in wikidata_enriched.json."""
    return frozenset(wikidata_props().values())


def pick(record, allowlist):
    """Build {output key: record[API field]} for the allowlisted fields only."""
    return {out: record.get(src) for out, (src, _reason) in allowlist.items()}
