# 72 — Enrichment scripts fetch only reviewed properties

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Enrichment scripts decide for themselves which properties to fetch from external sources, so a new or changed query can bring personal or restricted data into the published files without review.

- Each enrichment script (`wikidata_enrich.py`, `propublica_enrich.py`, and any other that writes into published data) fetches only an explicit, reviewed allowlist of properties, kept in one place with a one-line reason per property.
- Extend `scripts/check_site_data.py` so the published enrichment files may only contain allowlisted keys; anything else fails `just check`.
- Adding a property means editing the allowlist (a reviewable diff).

## Done when

- Every enrichment script reads its allowlist; a non-allowlisted key in published data fails `just check`
- A test covers an unexpected key
- `just check` passes

## Comments

**2026-12-10.** Done.

- Allowlist: `scripts/enrichment_allowlist.py`, one `(key, reason)` per property. Wikidata: 31 properties (13 person, 10 organisation, 8 external IDs), exactly the set published in `site/data/wikidata_enriched.json` today; each record may hold only `qid` and `properties`. ProPublica: 7 organisation fields and 4 filing fields, exactly what the script kept before (internal only, SRC-024). The reasons were written after the fact from how the site uses each property; review them as part of this diff.
- `wikidata_enrich.py` builds its SPARQL `VALUES ?prop` from the allowlist and drops any returned property not on it. `propublica_enrich.py` copies only allowlisted fields. `littlesis_enrich.py` writes bare IDs to a CUE overlay, not properties, so it has no allowlist.
- `check_site_data.py` now fails on any record key or property name in the published Wikidata file that is not allowlisted. Tests: unexpected property, unexpected record key, committed file passes, both scripts read the allowlist (query built from it, unlisted P968 binding dropped, extra ProPublica fields dropped), no family/email PIDs, every entry has a reason.
- Published file byte-identical before and after (`cmp`).

**Maintainer decision needed (not removed, per ticket scope):**

- `residence` and `date_of_birth`: personal data, published for some people who are less public than the rest of the graph. `residence` is the more sensitive of the two.
- `cause_of_death`, `place_of_burial`, `find_a_grave`: about deceased persons; low risk, but not obviously needed for the graph.
- `convicted_of`: criminal-record data.
