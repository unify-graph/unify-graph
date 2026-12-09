# 17 — Candidate sweep

Type: task
Status: done
Blocked by: 11, 15, 16

Spec: [spec.md](../spec.md)

## What

ADR-004/006. New `scripts/candidate_sweep.py` that writes `.kb/candidates.cue`.

Steps, in order:
1. Inputs: Epstein Exposed persons (from ticket 16's cache) and the rhowardstone v6 person registry (IDs and names only; no connections, per ADR-008). DugganUSA EFTA hits are corroboration only.
2. Normalise each name with the shared helper. Drop matches on existing names/aliases. Drop surname-only and redacted names. Also flag excluded classes the data can show (e.g. rhowardstone victim/minor tags if present) as `excluded`, with the reason.
3. Merge across sources on the normalised key and fill `extractions`. Pull doc/flight counts where the source gives them.
4. Keep existing `rejected`/`excluded` records. Re-open one to `pending` only if a new extraction source or a new document appears.
5. Never touch `promoted` records or human nominations except to update `last_seen`.
6. Write deterministically (sorted keys).

Record the pool sizes in Comments: raw counts per source, after dedup, overlap, and pending with ≥ 2 extractions. The overlap is still unmeasured (ticket 03 facts).

## Done when

- `candidates.cue` generated; a second run is a no-op
- [withheld candidate] and Larry Visoski appear with 2+ extractions; 'Trump', 'Wexner', 'Prince Andrew' do not appear
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Pending decisions (2026-12-09)

Don't implement until these are settled under ticket 03 Comments:

1. **Privacy of excluded records:** this repo pushes to GitHub and Pages. Should `excluded` records for victims and minors live in a gitignored local file, or be stored only under a non-reversible key?
2. **rhowardstone v6 is leads-only** (reported by the source-catalog session as a user decision): can v6 names still count as an extraction toward ADR-004 rule 2, or only as a lead?

## Resolved (2026-12-09, ADR-009)

1. Protected exclusions (victims not publicly self-identified, minors) are committed only as a salted hash. The name and salt go in a gitignored local file; add it to `.gitignore`.
2. rhowardstone v6 is a **lead**, not an extraction. Record it in a `leads` field, not in `extractions`, and don't count it toward ADR-004 rule 2.

## Comments

### 2026-12-09: implemented (branch `ticket/17-candidate-sweep`)

**Script** `scripts/candidate_sweep.py` (also `just candidates`, `--dry-run`, `--date`). It reads local caches only and makes no requests unless you pass `--refresh-registry`.
- SRC-003 Exposed v2 persons: ticket 16's cache, `.cache/exposed/persons-2026-12-09.csv` (1,850 rows, sha256 `b3189fd8…f94f`), read through `load_persons()`. This is the **extraction**. It also gives `doc_count` and `flight_count`.
- SRC-004 rhowardstone v6 registry: `.cache/rhowardstone/persons_registry-2026-12-09.json` (1,614 rows, sha256 `531b33f4…74cc`). `rhowardstone_merge.py` keeps no cache, so the sweep did not re-fetch. It used a copy that another session downloaded today. [UNCERTAIN] That copy's provenance is unverified: it is not certain it is the current `main`, though its row count matches ticket 01. The sweep stores it **only as `leads.rhowardstone_v6`** (ADR-009), never as an extraction, and takes names and slugs only (ADR-008).
- DugganUSA: **no input this run.** `duggan_sweep.py` keeps no per-name cache, and `duggan_evidence.cue` and `documents_generated.cue` key existing entities only. Querying the API for candidate names would be a new sweep, so it is out of scope under the network rule. As a result, no candidate has ≥ 2 extractions yet.
- Steps:
  1. Drop a person whose slug is already an entity's external ID.
  2. Drop a person who matches an entity name or alias through `_match.py`. The match uses the name, multi-token aliases, and variants without initials or middle names, and an ambiguous result also drops. This is how `a-marie-villapania` drops against marie_villafana (0.90 without the initial). Also drop a same-surname first-name prefix ("Alex Acosta" vs "Alexander Acosta").
  3. Drop one-word names, hyphenated ones included ("Bono", "Jay-Z"), initial+surname and title+surname names ("Mr. Jones", "Judge Kaplan"), role descriptions ("Operations Lieutenant", "Juror No. 1") and redacted/placeholder names.
  4. Merge across sources on an exact normalised name or alias. Never fuzzy.
- Protected classes: only rhowardstone `category: victim/minor` marks them. Exposed has no such field. I reviewed, with names masked, the Exposed bios and the rhowardstone description, involvement and metadata texts that mention victim, survivor, minor, girl or accuser (23 registry entries). None describes the person themselves as a non-public victim or a minor. They are counsel, accused people, people mentioned in testimony, and one "Minority Leader". **1 protected record** is committed as a salted hash, with no name, leads or counts. The name and salt are in the gitignored `.kb/candidates.local.cue`, whose salt was generated on this run. A check found no plain protected name, key or salt in any tracked file.
- Existing records: the 4 human nominations got `last_seen` only. All four are in Exposed (`ted-waitt`, `doug-band`, `hillary-clinton`, `tova-noel`), and `doug-band` and `tovah-noel` are rhowardstone leads. Per the brief, the sweep did not add these to the nominations, so a reviewer can add them by hand. With 0 extractions, the nominations now rank below the 20-cap of `candidateQueue`. Rejected and excluded records are kept and re-opened only when a new extraction source appears; protected ones are never re-opened. Pending sweep records missing from a later run are kept, or dropped once they match an entity. I checked re-open, suppress and promoted-untouched with a temporary fixture.
- Output is the block between `// BEGIN GENERATED` and `// END GENERATED` in `.kb/candidates.cue`: one record per line, sorted, with a blank line between records so `cue fmt` doesn't realign everything. A second run reports `unchanged` and `cmp` is identical. `proposed_connection` is left empty because no registered document names a candidate.

**Pool sizes:**

| | Exposed (extraction) | rhowardstone v6 (lead) |
|---|---|---|
| Raw | 1,850 | 1,613 with a valid slug (1,614 rows) |
| Already an entity (ID) | 86 | 83 |
| Already an entity (name/alias/nickname) | 7 | 18 |
| Redacted / placeholder | 8 | 67 |
| Surname-only / mononym / role / unresolvable | 23 | 272 |
| Kept | 1,726 | 1,173 |
| Same-source duplicates merged | 2 | 34 |

- After dedup: **1,930 records** = 1,925 sweep pending + 4 human nominations + 1 protected. Every non-protected record is pending.
- Cross-source overlap (Exposed + rhowardstone lead): **935**. Exposed only: 789. rhowardstone only: 206, with 0 extractions, so they rank last.
- **Pending with ≥ 2 extractions: 0.** Exposed is the only extraction source until DugganUSA corroboration exists.
- Top 20 `candidateQueue` (all with 1 extraction, ranked by doc_count): 20 names, listed here originally and redacted on 2026-12-09 under ADR-011 (none was verified as a public figure).
- 'Trump', 'Wexner' and 'Prince Andrew' are absent; I checked by key and no namesake key is present either. Other family members appear as separate candidates (names redacted under ADR-011).
- **The two staff names in Done-when have 1 extraction** (Exposed) plus a rhowardstone lead, not 2. That is because v6 no longer counts (ADR-009) and DugganUSA has no candidate data yet. The "2+ extractions" done-when cannot be met with the current inputs.

**Open:**
- A DugganUSA per-candidate lookup, with a cache, is needed before any candidate can reach ADR-004 rule 2.
- The rhowardstone-only leads are noisy: OCR variants and people who are only mentioned, such as heads of state. They have 0 extractions, so they never reach the queue on their own.
- Some rhowardstone-only and Exposed names are publicly self-identified survivors. They are not a protected class (ADR-004), but ticket 18's review should confirm each one.
- Exposed `black_book_entry` persons with 0 docs could be the `contact_list_only` class. They were not auto-excluded, because exclusion is sticky and doc-count ranking already puts them last. Ticket 18 can exclude them by hand.
- `just check`: 0 mismatches. `.kb` passes `cue vet -c=false .` with and without the local file.

### 2026-12-09 — reopened (ADR-011)

The first sweep (branch `ticket/17-candidate-sweep`, 637490d) found 0 candidates with 2 extractions and committed names in plain text. It is **not merged**. Rework per ADR-011: corroboration from held document text plus a bounded DugganUSA query, extractions filled on human nominations, and hashes by default for every candidate not verified as a public figure.

### 2026-12-09 — reworked per ADR-011 (branch `ticket/17-candidate-sweep-v2`)

The first attempt's script was brought in as a squash, not a merge, so its commits with plain names never become ancestors of this branch. Its generated block was discarded and regenerated from the four human nominations plus the one protected record. The protected record's salt was carried over.

**Corroboration (ADR-011).**
- `doc:house_oversight`: the 21 registered `HOC-*` documents, from `.cache/oversight/text/<stem>.txt` → `HOC-<stem>`.
- `doc:senate_finance`: `SFC-wyden-report-2026-08-04`, from `.cache/senate-finance/report.txt`.
- How a match works:
  - Each text becomes one normalised token stream. Lines are joined, trailing transcript line numbers and possessive 's are stripped, and normalisation is `_match.normalize`.
  - A candidate matches when any of its full names (Exposed or rhowardstone name or alias, at least 2 tokens, never surname-only or initial+surname) appears there exactly, token for token. A following Jr/Sr breaks the match.
  - The value is the smallest matching document ID, and only registered documents count.
- Not used:
  - CourtListener: its cache holds docket party lists, and none of those dockets is a registered `#Document`.
  - Grand jury transcripts: no text is held, on purpose, because witnesses include victims.
- `duggan_usa`: there is a client in `scripts/_duggan_client.py`, cached in the gitignored `.cache/duggan-names/` with file names that are hashes of the query.
  - **Blocked: DugganUSA now rejects anonymous calls ("API key required").** No key was found in the environment or in `~/.config/unify-graph/`. I did not register, because registering sends personal details and needs the maintainer.
  - Once a key is in `a local env file outside the repo` (`DUGGAN_API_KEY=…`), run `just candidates --duggan`. It queries the top 100 pending candidates by Exposed doc count, stops cleanly at the free tier's 10/day quota (HTTP 429), and resumes from the cache. A hit counts only if its `people` list or preview contains the exact full name, and only the EFTA ID is kept.
  - This run: 100 targets, 0 cached, 0 fetched.
- rhowardstone v6 is still only a `leads` entry.

**Human nominations.** All four got extractions (`epstein_exposed` and `doc:house_oversight`), plus leads and counts where the sources have them. Status is unchanged.

**Privacy rule (allow-list).** A sweep-raised name is committed in plain text only when all three hold:
1. Epstein Exposed `category` is `celebrity`, `politician` or `royalty`.
2. The Exposed `short_bio` has none of victim(s), survivor(s), accuser(s), minor(s), underage, girl(s), abused, trafficked, Jane Doe(s) or plaintiff(s). This check demoted 11 allow-listed people to hashed.
3. rhowardstone has no victim/minor tag.

The record then carries `public_basis: "epstein_exposed_category:<cat>"`. A reviewer can set `public_basis: "human_verified"` by hand, and the sweep keeps that.

Everything else is committed by `key_hash` only. A hashed record has no name, leads, counts or `public_basis`, and every extraction value is hashed. Counts stay out because an exact doc/flight count pair can be looked up in the public Exposed export. Names, plain values and counts live in the gitignored `.kb/candidates.local.cue`.

Categories left off the list: associate, business, legal, academic, socialite, staff, military-intelligence, social, other and person-of-interest. They include employees, counsel and people who are only mentioned.

CUE now enforces this:
- a plain sweep record needs `public_basis`
- `key_hash` ⇒ no name, leads, counts, `public_basis`, `proposed_connection` or `promoted_as`, and every extraction value is a hash
- a hashed record is never `promoted`
- a protected record must be hashed
- when the local file is present, every hashed key and every extraction value is recomputed from the salt

**Pool numbers (this run):**

| | Exposed (extraction) | rhowardstone v6 (lead) |
|---|---|---|
| Raw | 1,850 | 1,613 with a valid slug (1,614 rows) |
| Already an entity (ID) | 86 | 83 |
| Already an entity (name/alias/nickname) | 7 | 18 |
| Redacted / placeholder | 8 | 67 |
| Surname-only / mononym / role | 23 | 272 |
| Kept | 1,726 | 1,173 |
| Same-source duplicates merged | 2 | 32 |

- After dedup: 1,930 groups. Overlap of Exposed and rhowardstone: 935. Exposed only: 789. rhowardstone only: 206.
- Document extractions: `doc:house_oversight` on 168 candidates, `doc:senate_finance` on 12, `duggan_usa` on 0.
- Records: 1,930.
  - 1,925 sweep pending: 227 plain (celebrity 96, politician 119, royalty 12) and 1,698 hashed.
  - 4 human nominations (plain, pending).
  - 1 protected exclusion (hashed).
- Extractions per pending record: 0 → 197 (all hashed), 1 → 1,569, 2 → 154, 3 → 9.
- **Pending with ≥ 2 extractions: 163.** 33 are plain (4 human nominations and 29 allow-listed public figures) and 130 are hashed.
- Done-when: both staff names in Done-when now have 2 extractions (Exposed and a House Oversight transcript). They are hashed. 'Trump', 'Wexner' and 'Prince Andrew' are absent by key.

**Top 20 `candidateQueue`:** all 20 are hashed. 9 have 3 extractions (Exposed, House Oversight and Senate Finance) and 11 have 2. No public-figure name reaches the top 20. Run `cue export . -e candidateQueue` in `.kb` with the local file present to see the names, locally only.

The highest-ranked plain sweep records with 2 extractions are listed here for ticket 18. All are allow-listed and named in a House Oversight document:
- Frederic Fekkai, Terje Roed-Larsen, Olivier Colom, David Gergen, Dick Cavett, Benjamin Netanyahu, Thorbjorn Jagland, Philip Levine, Joe Biden, Brian Vickers
- Stacey Plaskett, Chris Tucker, Jeff Sessions, Mick Jagger, Mohammed bin Salman, Ron DeSantis, John de Jongh, Sandy Berger, Robert F. Kennedy Jr., Jimmy Buffett
- Ira Magaziner, Jamie Raskin, Dr. Mehmet Oz, Ro Khanna, John Glenn, Andy Biggs, Nancy Mace, John Phelan, Marjorie Taylor Greene

**Checks:**
- `.kb` passes `cue vet -c=false .` with and without the local file, and `candidateQueue` exports in both cases (names only with the file).
- Negative fixtures fail as they should: a tampered local value, a plain sweep record without a basis, a hashed record with a name or a count or a plain extraction, a protected record without a hash, and a hashed promoted record.
- A second run reports `unchanged` for both files and the sha256 is identical.
- `just check`: 0 mismatches.
- A scan of tracked and staged files for every hashed person's name and Exposed or rhowardstone slug finds none in this branch's changed files except this ticket's Done-when, which is older text.
  - It does find some in files this branch does not touch: ticket 01, 03, 11, 16, 19 and 24 comments, `senate_finance_evidence.cue`, `scripts/discover*.py`, `scripts/wikidata_enriched.json`, `temporal.cue`, `flows.cue`, `documents.cue` and `.kb/decisions.cue`.
  - [UNCERTAIN] Some of those are namesakes or entity-adjacent mentions. Whether to scrub them is left to the maintainer, in a separate ticket.

**Open:**
- DugganUSA API key (above). Without it `duggan_usa` stays empty.
- ADR-006 re-raise on a **new document** is not implemented. A rejected or excluded record re-opens only on a new extraction source. Each source stores only the smallest matching ID, and hashed values hide changes. A fix would keep the full set of matched IDs in the local file and compare against it. No rejected or excluded records exist yet, so this changes no output today.
- [UNCERTAIN] An exact full-name match can still hit a namesake, for example a common name in a long transcript. Ticket 18 should check each document hit.
- Many hashed candidates are plainly public (bank executives, lawyers, academics). Ticket 18 can mark them `human_verified` one by one. Widening the category allow-list needs a decision first.
