# 97 — Read guard points to AGENTS.md

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

The read guard from ticket 96 told Claude the rule came from "CLAUDE.md, context budget". The rules now live in AGENTS.md under "Context and privacy"; CLAUDE.md only points there. Name the right file and section in the refusal messages and the module docstring.

## Done when

- The guard's messages name AGENTS.md, "Context and privacy"
- `just claude-hooks-test` and `just check` pass

## Comments

**2026-12-12:** Done. Wording only; no behaviour change.
