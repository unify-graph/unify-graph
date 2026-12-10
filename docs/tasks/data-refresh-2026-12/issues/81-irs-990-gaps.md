# 81 — IRS 990 gaps: pre-2018 returns, missing batches, COUQ

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Ticket 67 registered the foundations' e-filed returns from the IRS Form 990 Series Downloads (SRC-025), which start at tax year 2018. Left over:

- **Returns before tax year 2018** (the years that matter most for Gratitude America and COUQ Foundation) are in no current IRS bulk distribution. The IRS's Tax Exempt Organization Search (TEOS) serves copies of some returns per EIN. Decide whether to register those by hand as `IRS990-<EIN>-<YYYYMM>` documents, citing the TEOS copy (no automated sweep).
- **Indexed but in no batch ZIP:** the TY2021 returns of clinton_foundation and gratitude_america. Re-run `python3 -I scripts/irs990_sweep.py` after the IRS posts new batches; it registers them once they are in a batch.
- **clinton_foundation TY2019:** no e-filed return in the IRS index 2019-2026.
- **couq_foundation:** no IRS-confirmed EIN. The internal lead (SRC-024) gives an EIN with returns for 2002-2012 only, none in the IRS downloads, and it is not on the EO BMF. Confirming the EIN needs an IRS record (TEOS, or a determination letter).
- **42 hashed 990-raised candidates** wait in the normal review queue; each has only the 990 as an extraction, so none can be promoted until a second independent extraction names them.

## Done when

- A maintainer decision on TEOS copies is recorded in `.kb/sources.cue` (SRC-025)
- The sweep has been re-run after the IRS's next batch, and the result noted here
- COUQ Foundation's EIN is confirmed from an IRS record, or recorded as unconfirmable

## Comments

**2026-12-10.**
- **TEOS:** copies of returns may be registered by hand, one at a time, when a return backs something in the graph; no script reads TEOS, which refuses automated clients (HTTP 403). Recorded in SRC-025 (`.kb/sources.cue`, `docs/sources/README.md`).
- **Re-run:** `scripts/irs990_sweep.py` on 2026-12-10 with a fresh IRS downloads page and 2026 index: no change. The TY2021 returns of clinton_foundation and gratitude_america are still in no batch ZIP; re-run after the IRS posts new batches.
- **COUQ Foundation:** its EIN cannot be confirmed from the IRS bulk records (no return in the 2019-2026 index, not on the EO BMF), so it stays unconfirmed and nothing about it is published. Confirming it needs a hand lookup in TEOS.
- **Hand lookups left for a maintainer** (optional): TEOS copies of Gratitude America's and COUQ Foundation's pre-2018 returns, registered under the rule above if they back a flow, a connection or a description.
- The 42 hashed 990-raised candidates stay in the normal review queue.

