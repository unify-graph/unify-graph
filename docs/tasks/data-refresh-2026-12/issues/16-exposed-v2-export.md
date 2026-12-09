# 16 — Epstein Exposed v2 export

Type: task
Status: done
Blocked by: 11

Spec: [spec.md](../spec.md)

## What

ADR-008: move `scripts/epstein_exposed_sweep.py` from the undocumented v1 API to the anonymous v2 `/api/v2/export/persons` CSV (≈1,850 persons). Respect the 100 requests/hour limit. Cache the export under a gitignored path with its fetch date.

- Write the overlay to `epstein_exposed_ids.cue` directly (with a `--stdout` flag for diffing). Stop writing to stdout only (ADR-006 onboarding item 4).
- Emit ADR-001 provenance (source, fetch time, row count).
- Expose the full person list to the candidate sweep (ticket 17), via the cached CSV or a function.

## Done when

- Overlay regenerated from v2; match count recorded in Comments and ≥ the 82 from ticket 01
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09: implemented (branch `ticket/16-exposed-v2-export`)

**Script** `scripts/epstein_exposed_sweep.py` (also `just exposed`):
- Reads `https://epsteinexposed.com/api/v2/export/persons` (anonymous CSV) with one request per `--refresh`. Otherwise it reuses the newest cache, so a normal run makes no requests. The 100 req/h limit is never close.
- Cache (gitignored, `.cache/`): `.cache/exposed/persons-YYYY-MM-DD.csv` (UTC fetch date) plus `persons-YYYY-MM-DD.json` with url, `fetched_at`, sha256, bytes, row count and the `x-ratelimit-*` headers.
- The script writes `epstein_exposed_ids.cue` directly. `--stdout` prints the overlay instead, for diffing, and `--dry-run` only reports. `--csv PATH` uses a given file. `--no-source-aliases` matches on the export's primary name only.
- **ADR-001 provenance** is in the overlay's header comment: source, URL, fetch time, row count and CSV sha256. That header is what gets committed, since the JSON beside the CSV lives in the gitignored cache.
- Matching uses `scripts/_match.py` on our name + aliases against the export's `name` + its `aliases` column (`;`-separated).
- Keep-existing policy, as in the other sweeps: an ID already in the overlay is kept, with a `// kept: <why>` comment and a `KEPT` line on stderr, when the new match differs, when there is no match or a tie, or when the slug has left the export. Nothing is dropped silently.
- Untrusted input: slugs must match `^[A-Za-z0-9][A-Za-z0-9-]*$`, and duplicate slugs abort the run. Names placed in comments are stripped of control characters, quotes and backslashes. Run with `python3 -I`.
- **For ticket 17:** `from epstein_exposed_sweep import load_persons` → `persons, meta = load_persons(refresh=False)`. This gives all 1,850 rows as dicts; `aliases` is a list, the `*_count` columns are ints and `black_book_entry` is a bool. Run it with `scripts/` on `sys.path`. The raw CSV is the newest `.cache/exposed/persons-*.csv` (`latest_cache()`).

**Run** (fetched 2026-12-09T16:30:23Z, 1,850 rows, sha256 `b3189fd8…f94f`):

| | IDs | How |
|---|---|---|
| Before: overlay from v1, 2026-04-25 | 82 | 79 exact, 3 fuzzy |
| Ticket 11 dry run (v1, not written) | 86 | 79 exact, 4 alias, 3 fuzzy |
| **After: v2 export, with export aliases** | **86** | 79 name = name, 7 through an export alias, 0 fuzzy, 0 kept |
| v2 export, `--no-source-aliases` | 86 | 79 exact, 4 alias, 3 fuzzy; same slugs |

**Diff against the old overlay: 0 dropped, 0 changed, 4 added.** All 82 old slugs are still in the export, and each one is rematched to the same slug.
- Added: eva_dubin → `eva-andersson-dubin`, ken_starr → `kenneth-starr`, pam_bondi → `pamela-j-bondi`, prince_andrew → `prince-andrew`. These are the four that ticket 11 found.
- Changed comment only: brad_edwards (`bradley-edwards`), emmy_taylor (`emmy-tayler`) and glenn_dubin (`glen-dubin`) used to be fuzzy matches (0.89/0.91/0.95). They now match exactly, because the export lists our spelling as an alias of that record. The slug is unchanged, so the earlier fuzzy review is confirmed by the source itself.
- Export aliases: both modes give the same 86 slugs and no ambiguous entities, so using the export aliases cost nothing and turned 3 fuzzy matches into exact ones. They are on by default.

**Still no ID** (49): 44 organisations, places, aircraft and other non-person entities (the export lists persons only), plus alberto_gonzales, bart_stephens, philippe_laffont, steve_cohen and virginia_giuffre, as in ticket 11.

**Notes:**
- The export has a second record, `a-marie-villapania` ("A. Marie Villapania", AUSA, 0 docs). It looks like an OCR variant of `marie-villafana` (558 docs), which we keep. It is not matched, since there is no fuzzy match at 0.85. This is a possible source duplicate for ticket 17's dedup.
- One slug has an uppercase letter: `withheld-slug` ("[withheld candidate]", black-book attorney). The slug check allows uppercase so that ticket 17 sees every row.
- The top untracked persons match ticket 01's list ([withheld candidate] 39,857 docs, Paul Morris, Stewart Oldfield, Larry Visoski, …).
- Docs updated: README refresh section, `.kb/sources.cue` SRC-003 (CSV URL, format csv, 86 of 135), `.kb/protocols.cue` PROTO-002 (was v1 pagination) and `docs/sources/README.md` row 003.
- Checks: `just check` passes (0 mismatches; the 8 warnings were already there), and `python3 scripts/_match.py --selftest` passes (12 tests).
