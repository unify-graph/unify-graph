# 95 — Canvas for repository interaction types

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Add a workspace canvas showing the interaction patterns available to this repository:
open input, agent-facing actions, same-origin HTTP endpoints, live instance state,
and server lifecycle.

## Done when

- The canvas extension exists under `.github/extensions/unify-graph-interactions/`.
- Its declaration and runtime registrations match.
- The canvas opens, exposes working agent actions, and reuses state for a stable instance ID.
