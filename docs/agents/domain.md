# Domain Documentation

How agents should consume this repository's domain documentation.

## Before exploring

Read `GLOSSARY.md` at the repository root. It defines the terms used for graph entities,
connections, documents, evidence, intake, source roles, candidates, and promotion.
Use that vocabulary in issue titles, code, tests, and proposals.

Then read the CUE decisions that affect the area:

- `.kb/decisions.cue` contains the ADRs for this repository.
- `*.cue` at the root contains the authoritative data model and constraints.
- `.kb/sources.cue` is the source registry; source-specific terms and licences are in
  `docs/sources/README.md`.

This repository does not use `docs/adr/` or `GLOSSARY-MAP.md`.

## Use the glossary

Do not introduce synonyms that conflict with `GLOSSARY.md`. In particular:

- use **Entity**, **Connection**, **Document**, and **Evidence citation** for graph concepts;
- use **Source**, **Corpus**, **Extraction**, **Sweep**, **Candidate**, and **Promotion**
  for intake concepts;
- describe graph measures without inferred personal implications.

If a needed concept is absent, add a reusable domain term only after it is resolved through
the project workflow and model vocabulary.

## Flag decision conflicts

If a proposed change contradicts an ADR in `.kb/decisions.cue`, surface the exact decision
and explain the tradeoff rather than silently overriding it. Example:

> Contradicts ADR-009: the proposed source is not permitted under its licence or publication role.
