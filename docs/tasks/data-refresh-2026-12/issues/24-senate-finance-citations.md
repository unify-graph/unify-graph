# 24 — Senate Finance citations

Type: task
Status: done
Blocked by: 09, 10, 13

Spec: [spec.md](../spec.md)

## What

ADR-006/008, SRC-016. Senate Finance Committee (Wyden) material, including the "Looking the Other Way" report (2026-08-04).

- Register the report(s) as `#Document` (doc_type `report`) and the EFTA/Treasury records they cite, where they can be addressed.
- Add evidence citations (`documentary`/`financial_record`) to the financial-institution entities they name (`financial_institutions.cue`). Where the report documents a money flow, cite it on the `flows`.
- Names the report gives that aren't in the graph go in Comments, not into candidates (ADR-006: evidence sources don't raise candidates).

## Done when

- Report registered; new citations resolve
- `cue vet ./...` and `./build.sh` pass; `.kb` passes `cue vet -c=false .`

## Comments

### 2026-12-09: implemented (branch `ticket/24-senate-finance-wayback`)

**Source.** finance.senate.gov returns 403 to automated clients, so by maintainer decision the PDF came from the Internet Archive capture `20261028023445` (SRC-021 mirror role, ADR-006), fetched once with the `id_` form. 67 pages, sha256 `18ff5992…c8c8e3`. finance.senate.gov was not contacted. The PDF and its text stay in the gitignored `.cache/senate-finance/`. Nothing from the text is committed beyond page/footnote numbers and short neutral descriptions. Page numbers are the printed ones, which equal the PDF page index.

**`senate_finance_documents.cue`** (hand-curated):
- `SFC-wyden-report-2026-08-04`, doc_type `report`. `url` is the original finance.senate.gov URL; `mirror` has the Wayback URL, snapshot `20261028023445` and the sha256. `mentions` has 23 entities: exact name/alias matches via `scripts/_match.py` `normalize()`, plus jp_morgan ("JPMorgan Chase"/"JPMC"), acosta ("Alex Acosta", p.16) and trump ("President Trump", p.53) added by hand.
- 30 EFTA stubs, one for each EFTA ID the footnotes cite (pp.12–13, 21, 28–29, 42–43, 46, 48–50). None was registered on this branch or on `ticket/19-house-oversight-sweep`. Each description gives the page, the footnote and the report's own one-line description. The EFTA PDFs were not read.

**`senate_finance_evidence.cue`**:
- `documentary` on 22 entities. Banks: bank_of_america, jp_morgan, deutsche_bank, barclays. Organisations and trusts: apollo, southern_trust, financial_trust, butterfly_trust, highbridge_capital, mc2_agency. People: epstein, leon_black, jes_staley, darren_indyke, richard_kahn, maxwell, nadia_marcinkova, glenn_dubin, eva_dubin, bill_gates, brunel, acosta. Each entity cites the report and the EFTA stubs whose citing passage names it. Page and footnote numbers are in the file's comments.
- trump is in the report's mentions but not cited, because the report mentions him only in passing on p.53.
- Flows, cited only where payer, payee and amount match the report:
  - black_to_epstein, `financial_record`: pp.5, 9–10, 14.
  - epstein_jp_morgan, `financial_record`: pp.15–16.
  - epstein_deutsche_bank, `financial_record`: pp.44–45, 48.
  - deutsche_bank_fine, `documentary`: pp.45, 58.

**Checks.** `just check` passes with 0 mismatches. Dangling evidence and dangling doc mentions are both 0. Documents go from 309 to 340, and flows with evidence go from 5 to 8. No site counts changed, so `check_counts.py --fix` was not needed.

**For the maintainer:**
1. **The JPMC settlement amounts may be swapped.** The report's p.58 table gives JPMC $290M to victims and $75M to USVI. `flows.cue` has `jp_morgan_usvi_settlement` = $290M and `jp_morgan_victim_settlement` = $75M, and jp_morgan's role/notes in `financial_institutions.cue` say "$290M USVI settlement". The report is not cited on either flow, and neither flow was edited.
2. **black_to_epstein** has period 2000–2015. The report gives 2012–2017, with $169.8M from the BofA SARs (p.10) and $158M from the Apollo board report (p.5). The flow was left as is.
3. **Not cited:**
   - deutsche_bank_victim_settlement and estate_victim_settlement: the amounts are in the p.58 table, which is sourced to press reports, but the destination is virginia_giuffre and the report never names her.
   - estate_restitution_fund: the report does not mention it.
   - dubin_epstein_investments: SAR details are confidential, so there is no direction or amount (pp.43–44).
   - apollo_epstein_advisory and staley_jpmorgan_facilitation: the report documents no such payment.
4. **Money movements with no flow in the graph** (no flows were created): Epstein→Maxwell, $31M (pp.16, 20); Epstein→MC2, $1M in 2005 (p.21); JPMC→Epstein, a $15M Highbridge fee (p.43); Black→USVI, a $62.5M settlement (p.13).
5. **Report-internal inconsistency:** the p.58 text says BofA paid $62.5M, but the table on the same page says $72.5M.
6. **Names not in the graph** (no candidates raised, ADR-006):
   - Bankers: Dimon, Erdoes, Cutler, Duffy, Casey, Paul Morris, Nelson, Barrett, Brigstocke, Matusow, Heller, Weiss, Oldfield, Packard and McHugh.
   - Harry Beller and Eileen Alexanderson.
   - On Black's side: [withheld candidate], [withheld candidate], Black Family Partners, Narrows Holding and Elysium Management.
   - Epstein entities: Southern Financial, Air Ghislaine and HBRK Associates.
   - BNY Mellon/Pershing.
