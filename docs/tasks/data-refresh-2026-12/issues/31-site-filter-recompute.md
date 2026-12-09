# 31 — Site filter recompute

Type: task
Status: needs-triage
Blocked by: 14

Spec: [spec.md](../spec.md)

## What

Ticket 14's "Show undocumented" switch only changes what is drawn. Sole-connector counts, BFS ring sizes, cascade totals, SPOF marks and the header counts still use the full graph, and the inspector panel doesn't refresh when the selected entity is hidden. Now that 135/135 entities are documented (after ticket 19), decide whether the switch is still worth keeping, or whether it should filter on a stronger state such as "reviewed".

## Done when

- `just check` passes
