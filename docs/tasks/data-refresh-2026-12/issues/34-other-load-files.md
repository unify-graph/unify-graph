# 34 — Other Oversight load files

Type: task
Status: done
Blocked by: 27

Spec: [spec.md](../spec.md)

## What

Ticket 27 covers only `HOUSE_OVERSIGHT_009.csv`, the one load file located (third-party gist). Locate load files (or an equivalent item index with Bates, custodian, author and email parties) for the other House Oversight releases: the 2025-09-02 DOJ batch (33,295 pages) and the 2025-09-08 and 2025-11-12 estate volumes. Prefer the official copies; record where each was found and whether it matches any third-party copy. If found, run ticket 27's `--load-file` mode over each, under the same rules (entity-named rows only, human-kept).

`needs-info`: nobody has found these files yet; this ticket is the search.

## Done when

- Each release is listed in Comments as found (URL, sha256, rows) or not found (where searched)
- Any registered rows follow ticket 27's rules
- `just check` passes

## Comments

**2026-12-10 search (agent, mth-peaceful-walrus):** The Google Drive folders linked from the release pages all return 404. Their Dropbox backups still work, and the Hugging Face dataset `public-records-research/epstractor-raw` (2025-11-16) mirrors each release's full folder tree.

| Release | Load file | Notes |
|---|---|---|
| 2025-09-02 DOJ batch | **Found**: `Prod 01_20250822/20250822.dat` (sha256 `47550a5b…ae8b`, 1,658 rows, Bates DOJ-OGR-00000001 to 00033295) and `.opt` (sha256 `cff098ca…8800`, 33,295 lines) | Third-party copy (HF `data/house_doj_2025_09`). The official Dropbox `scl/fo/98fthv8otekjk28lcrnc5` shows the `Prod 01_ 20250822` folder, but nobody could list inside it, so the official copy isn't hashed. **There are only 4 columns** (Prod Beg/End, Filename, FILE_PATH) and no custodian, author or email parties, so ticket 27's entity-named-row rule can only match on filenames. |
| 2025-09-08 estate | **None** | The official Dropbox `scl/fo/azl4abiwwixtvezmz0617` holds only `Request No. 1/2/4/8.pdf`, and HF has the same files. `Request No. 4.pdf` has no Bates stamps (the other three weren't checked). |
| 2025-11-12 estate | Only volume 009 exists | The official Dropbox `scl/fo/9bq6uj0pnycpa4gxqiuzs` DATA folder holds `HOUSE_OVERSIGHT_009.dat` (sha256 `7c7255ff776072645656b92b32be916944f331c46fe81ececd748134b4fe3c8c`, 2,897 rows, Bates 010477–033600, the same 28 columns as the gist CSV) and the `.opt` (sha256 `c792bcef…8cde`). The HF copy is byte-identical. IMAGES/001–012 are subfolders of volume 009, not separate volumes. |

- Ticket 27 can now cite the official DAT's sha256 alongside the gist's. The gist is a CSV conversion and nobody has compared the two cell by cell [UNCERTAIN].
- Bates HOUSE_OVERSIGHT_000001–010476, including the cited 000400, is in none of these three releases. It probably comes from some other production [UNCERTAIN].
- Not searched: archive.org, Kaggle, justice.gov.
- Nothing registered.

**For the human:** close as done (nothing further with party metadata exists), or file a follow-up to match the DOJ load file on filenames only.

**2026-12-10 (human):** closed as done. No further load file with party metadata exists; filename-only matching of the DOJ load file is not worth a ticket.
