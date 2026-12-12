# 99 — Flows paid to a stand-in entity: real recipient entities

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Six flows name a stand-in entity as `destination` because the real recipient is not an entity. The front end and analysis sweep added `paid_to` so the views, the JSON-LD and the FtM export show the real recipient, but `destination` still feeds the flow-participant checks and the graph.

| Flow | `destination` | `paid_to` |
|---|---|---|
| `deutsche_bank_fine` | `epstein` | NYDFS (regulator) |
| `jp_morgan_usvi_settlement` | `epstein` | US Virgin Islands government |
| `jp_morgan_victim_settlement` | `virginia_giuffre` | Epstein victims (class and fund) |
| `estate_victim_settlement` | `virginia_giuffre` | Epstein victims (class and fund) |
| `estate_restitution_fund` | `virginia_giuffre` | Epstein victims (class and fund) |
| `deutsche_bank_victim_settlement` | `virginia_giuffre` | Epstein victims (class and fund) |

Decide, per recipient, whether it becomes an entity (a regulator, a government, a settlement class or fund) and, if so, point `destination` at it. Recording a payment to a victims' class under a named person is the case to settle first.

## Done when

- Each of the six flows has a decision recorded here
- Where an entity is added, `destination` names it and `paid_to` is dropped; `just check` passes

## Comments

**2026-12-12.** The maintainer chose real recipient entities for all six flows. Three entities added (`organizations.cue`), each `Organization`, in an existing cluster, with links both ways to its payers. Senate Finance citations are in `senate_finance_evidence.cue`, following that overlay's convention.

| Flow | `destination` now | Flow evidence |
|---|---|---|
| `deutsche_bank_fine` | `ny_dfs` (New York State Department of Financial Services; cluster `doj`) | report p.45 (unchanged) |
| `jp_morgan_usvi_settlement` | `usvi_government` (Government of the U.S. Virgin Islands; cluster `doj`) | report p.58 table (new) |
| `jp_morgan_victim_settlement` | `epstein_victims` (cluster `victim`) | report p.58 table (new) |
| `estate_victim_settlement` | `epstein_victims` | report p.58 table (new) |
| `estate_restitution_fund` | `epstein_victims` | none: the report does not cover it |
| `deutsche_bank_victim_settlement` | `epstein_victims` | report p.58 table (new) |

- `paid_to` is dropped from all six; the field stays in `#Flow` for later cases.
- `epstein_victims` is a group: it names no individual and is not typed `Victim` (a person type). Its role text says so.
- `usvi_government` also links to `epstein`, from the Attorney General's complaint (`USVI-2020-COMPLAINT`).
- Each new link cites a registered document in `connection_details`, so the unevidenced-pair figure is unchanged.
- Figures: 167 entities, all documented; 372 connected pairs. `check_counts.py --fix` updated the README and site.
- Not added (follow-up, no flow yet): the report's table also lists Bank of America's $72.5M and the estate's $48M settlements with victims, and the estate's $105M with the USVI.
