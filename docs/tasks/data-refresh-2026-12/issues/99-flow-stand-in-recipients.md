# 99 — Flows paid to a stand-in entity: real recipient entities

Type: task
Status: ready-for-human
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
