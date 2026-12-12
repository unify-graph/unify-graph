# 92 — Agent documentation and repository layout

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

Standardize agent instructions and repository wayfinding:

- add a cross-agent `AGENTS.md`;
- reduce `CLAUDE.md` to a Claude compatibility shim;
- replace the generic domain-doc runbook with rules for `GLOSSARY.md`, CUE ADRs, and source docs;
- add concise layout READMEs for `scripts/`, `site/`, and active task directories;
- mark historical front-end plans and stale TODO/notebook references without changing current behavior.

## Done when

- `AGENTS.md` contains the canonical setup, ticket, privacy, verification, and layout guidance;
- `CLAUDE.md` points to `AGENTS.md` instead of duplicating it;
- `docs/agents/domain.md` describes this repository's actual documentation structure;
- directory READMEs distinguish source, generated output, tests, and task layout;
- stale plans and TODO/notebook guidance carry explicit historical or accuracy notices;
- tests and documentation checks pass.

## Comments

- 2026-12-11: Added cross-agent `AGENTS.md`, converted `CLAUDE.md` to a compatibility shim,
  corrected the domain runbook, added scripts/site/task-layout READMEs, and labelled stale
  historical documentation.
