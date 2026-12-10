# 19 — House Oversight sweep

Type: task
Status: done
Blocked by: 10, 11, 13

Spec: [spec.md](../spec.md)

## What

ADR-008, SRC-005. New `scripts/house_oversight_sweep.py`.

- Inputs:
  - 16 transcribed-interview PDFs (May–Nov 2026)
  - the 2026-11-10 majority report
  - the 2025 estate batches' load-file CSV (`HOUSE_OVERSIGHT_` Bates)
  - URLs are in `docs/new-releases-2026-12-research.md`. Discover new items through the sitemap/RSS; the WordPress REST API returns 401.
- `#Document` per item:
  - `doc_id`: the Bates ID where present, else `HOC-<witness-slug>-<yyyy-mm-dd>`
  - `doc_type`: `deposition` (transcripts) or `report`
  - `source`, `date`, URL
- Extract text to a gitignored cache only. Match entity names + aliases to fill `mentions` and the evidence overlay `house_oversight_evidence.cue` (strength `testimonial` for transcripts, `documentary` for the report).
- EFTA IDs cited in the majority report (71) become evidence citations to SRC-001 documents. Add stubs to `documents_generated.cue`.
- Never commit PDF text or long excerpts. Descriptions are one line.

## Done when

- Every Oversight item is a registered document; new evidence citations resolve
- Count of entities gaining a document recorded in Comments
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09 — implemented

- `scripts/house_oversight_sweep.py` writes `house_oversight_documents.cue` and `house_oversight_evidence.cue` (both generated). `documents_generated.cue` is untouched: the EFTA stubs go in `house_oversight_documents.cue` instead, so the DugganUSA regeneration cannot drop them. Run it with `.cache/venv/bin/python3 -I scripts/house_oversight_sweep.py [--offline] [--dry-run]`. It needs pypdf, installed in a gitignored venv (`python3 -m venv .cache/venv && .cache/venv/bin/pip install pypdf`). The PDFs and the extracted text are stored only in the gitignored `.cache/oversight/{pdf,text}/`.
- Discovery: on 2026-12-09, `release-sitemap*.xml` (lastmod ≥ 2026-04-25) and the `/release/feed/` RSS showed no Epstein item newer than the 2026-11-10 report. oversight.house.gov served everything without blocking. The script re-runs discovery online and prints anything that is not in its manifest.
- **Registered: 80 new documents.**
  - 20 transcripts, as `HOC-<witness>-<date>` with `doc_type: deposition`. These are the 16 in the ticket, plus three older ones the report page links again (Barr 2025-08-18, Acosta 2025-09-19 on Dropbox, Kellen 2026-05-21 on Google Drive) and Leon Black's 2026-09-03 non-appearance record.
  - The majority report, `HOC-majority-report-2026-11-10` (`report`).
  - `HOUSE_OVERSIGHT_000400` (pages 000400–000401 of the estate's address book, which the report reproduces).
  - 58 EFTA stubs. `EFTA02731082` was already registered, so it only gets `mentions` here.
  - Dates come from each transcript's cover page. Acosta and Kellen are image-only scans, so their dates come from the report's citations.
- **EFTA IDs:** the report has 71 EFTA occurrences, which are **59 unique IDs** (the research note's "71" counted occurrences). An ID is cited only on the entities named in its own citation, meaning the ID through the parenthetical after it. That gives 18 IDs cited on 8 entities (23 citations, all `documentary`). The other 40 citations name no entity in the graph, so they are registered without a citation.
- **Entities gaining a document: 96.** Three of them gain their first registered document: `darren_indyke`, `pam_bondi`, `richard_kahn`. The report's `undocumented_entities` goes from 3 to 0.
- Citations: 505 in total. 481 are transcript/report citations, with `testimonial` for transcripts and `documentary` for the report and the non-appearance record. 23 are EFTA citations and 1 is a Bates citation (`epstein`).
- `mentions` come from exact name/alias matches via `_match.py` on 1–4-token n-grams of the text, plus the witness from the manifest.
  - The n-grams come from both the plain text and the text with possessive 's removed, so "Elon Musk's" and "Duke of York's" match.
  - An n-gram directly followed by Jr/Sr/II/III/IV is dropped, so "Donald Trump Jr." never yields `trump`. No "Trump Jr" appears in these texts anyway.
  - One-token names (HSBC, Barclays) were checked in context and are real mentions. A witness's own transcript often uses a form the graph does not have, such as "WILLIAM H. GATES, III" or "LESLIE H. WEXNER". Names that are mentioned only because a list was read out ("Bill Richardson?") still count as mentions.
- Not overridden: `epstein` already cites `EFTA02731082` as `court_filing`, so that citation was skipped rather than restated as `documentary`.
- **Witnesses not in the graph** (not raised as candidates, ADR-006): Ted Waitt, Tova Noel, Doug Band, Hillary Clinton. They are already human nominations under ADR-008.
- **Names in EFTA citations that are not in the graph:** Matt Menchel, [withheld candidate], [withheld candidate], [withheld candidate], [withheld candidate].
- **Fuzzy matches (not written).** These could become aliases:
  - "Kathy Ruemmler" → `kathryn_ruemmler`
  - "JPMorgan Chase" / "J.P. Morgan Chase" → `jp_morgan`
  - "Leslie (H.) Wexner" → `wexner`
  - "William P. Barr" → `bill_barr`
  - "Alberto R. Gonzales" → `alberto_gonzales`
  - "Robert S. Mueller" → `robert_mueller`
  - "Little Saint James Island" → `little_st_james`

  Transcript misspellings: "Casey Wassermann", "Richard Khan", "Leo Botstein", "Virginia Guiffre". False positives that were correctly left out: James Comer ≠ `james_comey`, "Q Foundation" ≠ `couq_foundation`, Michael Miller ≠ `michael_milken`.
- [UNCERTAIN] Staley's interview date: the cover page says 2026-07-24 and the report cites July 23. I used the cover page.
- Provenance (ADR-001): the header of `house_oversight_documents.cue` gives each item's retrieval date and full sha256. The URL is in each document's `url` field.
- Not done (follow-up): the 2025 estate and DOJ batches (`HOUSE_OVERSIGHT_` load-file CSV) were not registered item by item. The third-party gist's `HOUSE_OVERSIGHT_009.csv` alone has about 2,900 rows (Bates up to `HOUSE_OVERSIGHT_033600`), with no name index. They are mostly pre-window and are not cited by anything in the graph. Only the Bates range the report cites is registered. This needs a decision on whether 2.9k+ uncited stubs belong in the registry. The Acosta and Kellen scans were not OCR'd, so their only mention is the witness.
- Risk for later: `duggan_sweep.py` treats only `documents.cue` as hand-registered. If DugganUSA later cites one of these 58 EFTA IDs, it will emit a stub whose `description`/`source` conflict with the one here, and `cue vet` fails. The fix is for it to read `cue export -e documents` and skip, or emit only `mentions` for, IDs that other files register.
- Verified: `just check` passes (vet, `.kb` vet, build, 0 count mismatches). Dangling evidence stays at 0, and every new citation resolves.
