# 34 — Other Oversight load files

Type: task
Status: needs-info
Blocked by: 27

Spec: [spec.md](../spec.md)

## What

Ticket 27 covers only `HOUSE_OVERSIGHT_009.csv`, the one load file located (third-party gist). Locate load files (or an equivalent item index with Bates, custodian, author and email parties) for the other House Oversight releases: the 2025-09-02 DOJ batch (33,295 pages) and the 2025-09-08 and 2025-11-12 estate volumes. Prefer the official copies; record where each was found and whether it matches any third-party copy. If found, run ticket 27's `--load-file` mode over each, under the same rules (entity-named rows only, human-kept).

`needs-info`: nobody has found these files yet; this ticket is the search.

## Done when

- Each release is listed in Comments as found (URL, sha256, rows) or not found (where searched)
- Any registered rows follow ticket 27's rules
- `just check` passes
