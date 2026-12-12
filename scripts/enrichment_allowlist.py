"""Reviewed allowlists for the enrichment scripts (ticket 72).

Each enrichment script fetches only the properties listed here, and
scripts/check_site_data.py fails `just check` when a published enrichment file
holds a key not listed here. Adding a property means editing this file, so the
change shows up as a reviewable diff. Every entry carries a one-line reason.

Never add: family members (Wikidata P451 partner, P26 spouse, P22 father,
P25 mother, P40 child, P3373 sibling) or email (P968), residence (P551), date of birth (P569), cause of death
(P509), place of burial (P119) or Find a Grave IDs (P535). Privacy, maintainer
decisions 2026-12-10; check_site_data.FORBIDDEN_KEYS also rejects them.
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
        "P27": ("citizenship", "nationality shown on the entity card"),
        "P106": ("occupation", "identifies the person's public role"),
        "P1399": ("convicted_of", "criminal convictions on the public record"),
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

# --- FEC (scripts/fec_sweep.py -> fec_documents.cue, published through
# site/data/documents.json, SRC-026). One #Document per person x
# election cycle. Only these document fields are written; the FEC row
# values they carry are listed in FEC_ROW. ---
# {document field: reason}
FEC_DOCUMENT = {
    "doc_id": "FEC-<cycle>-<entity id>",
    "description": "cycle, contribution count, total, date span, top recipients (committee name, ID, amount; then an other-committees total), FEC filing and record IDs",
    "doc_type": "always financial_record",
    "source": "names the FEC bulk data set",
    "date": "first transaction date, for timelines",
    "year": "year of the first transaction",
    "mentions": "the contributor entity and, if already an entity, the recipient candidate",
}
# {FEC bulk column: reason}: the only contribution columns that reach the published data.
FEC_ROW = {
    "TRANSACTION_DT": "date of the contribution",
    "TRANSACTION_AMT": "amount (summed per recipient and cycle)",
    "CMTE_ID": "recipient committee ID",
    "CMTE_NM": "recipient committee name (committee master)",
    "FILE_NUM": "FEC filing ID, so the record can be checked",
    "SUB_ID": "FEC record ID of each contribution; older cycles have no FILE_NUM",
}
# Never published: the contributor's address and personal details. check_site_data
# rejects these as keys under any FEC document and rejects ZIP- or street-shaped text in it.
FEC_NEVER = frozenset({"street", "address", "city", "state", "zip", "zip_code", "employer",
                       "occupation", "contributor_street_1", "contributor_street_2",
                       "contributor_city", "contributor_state", "contributor_zip",
                       "contributor_employer", "contributor_occupation", "image_num",
                       "image_url", "pdf_url"})


# --- UK Companies House (scripts/companies_house_sweep.py ->
# companies_house_documents.cue, published through site/data/documents.json,
# SRC-028, ticket 89). One #Document per matched company (UKCH-<number>). ---
# {document field: reason}
CH_DOCUMENT = {
    "doc_id": "UKCH-<company number>",
    "description": "company name, number, category, status, incorporation and dissolution dates, SIC codes, previous names, snapshot date",
    "doc_type": "always registry_record",
    "source": "names the Companies House data product",
    "url": "the company's page on the public register",
    "date": "incorporation date, for timelines",
    "year": "year of incorporation",
    "mentions": "the organisation entity",
}
# Never published under a Companies House document: registered office address
# fields (never written by the sweep) and officers' personal details, for when
# officer appointments are added (they need the REST API and a key; deferred).
# check_site_data rejects these keys at any depth and UK-postcode-shaped text.
CH_NEVER = frozenset({
    "address", "registered_office_address", "regaddress", "address_line_1", "address_line_2",
    "care_of", "po_box", "post_town", "postal_code", "postcode", "locality", "region", "premises",
    "date_of_birth", "dob", "month_of_birth", "year_of_birth", "nationality",
    "country_of_residence", "usual_residential_address", "residential_address",
    "service_address", "occupation", "officer_address",
})

# --- IRS Form 990 summary (scripts/irs990_sweep.py -> scripts/irs990_summary.json,
# copied to site/data/irs990_summary.json by build.sh, published; SRC-025,
# ticket 78). Built from the IRS e-file XML in the shared cache, never from
# ProPublica. No person is ever named: foundations and grant recipients are
# graph entity IDs, and check_site_data checks them against entities.json.
# {key: reason}
IRS990_SUMMARY = {
    "source": "the .kb source ID the figures come from (SRC-025)",
    "attribution": "IRS credit shown with the figures",
    "foundations": "one record per foundation entity with an IRS-confirmed EIN",
}
IRS990_FOUNDATION = {
    "ein": "the IRS identifier the filings are listed under",
    "filings": "one record per e-filed return, by tax year",
}
IRS990_FILING = {
    "document_id": "the registered #Document (IRS990-<EIN>-<YYYYMM>) the figures cite",
    "form": "990, 990-PF or 990-EZ: which totals the return reports",
    "tax_year": "year the tax period ends in",
    "tax_period_end": "end date of the tax period",
    "revenue": "total revenue for the tax year",
    "expenses": "total expenses for the tax year",
    "assets_eoy": "total assets at the end of the tax year",
    "grants_paid": "total grants paid, as reported on the return",
    "grants": "grants to organisations that are graph entities (Schedule I or 990-PF)",
}
IRS990_GRANT = {
    "recipient": "graph entity ID of the recipient organisation (never a person)",
    "amount": "cash plus non-cash grant amount in US dollars, summed per recipient",
}

# --- GLEIF (scripts/gleif_sweep.py -> gleif_documents.cue, published through
# site/data/documents.json, SRC-027, ticket 88). One #Document per GLEIF parent
# relationship record between two entities. Identifiers and relationship facts
# only; check_site_data rejects other fields and address-shaped text. ---
# {document field: reason}
GLEIF_DOCUMENT = {
    "doc_id": "GLEIF-RR-<child LEI>-<parent LEI>",
    "description": "child and parent entity names with their LEIs, direct and/or ultimate parent, relationship status and period",
    "doc_type": "always registry_record",
    "source": "names the GLEIF Level 2 relationship data",
    "url": "the GLEIF API record, so the fact can be checked",
    "notes": "relationship type, registration status, corroboration level, record update date",
    "mentions": "the child and the parent entity",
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
