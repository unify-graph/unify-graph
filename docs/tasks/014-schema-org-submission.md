# Task: Schema.org Submission

Status: ready-for-human

## Goal
Submit unify-graph JSON-LD context and dataset schema to Schema.org community group for standardization and interoperability feedback. Contribute vocabulary extensions if needed.

## Approach
1. Audit current JSON-LD context (already in exports.cue and index.html) for Schema.org compatibility
2. Map custom unify: predicates to Schema.org where possible (Person, Organization, Place, CreativeWork, etc.)
3. Document non-standard extensions with rationale (e.g., unify:bottleneckScore for network analysis)
4. Create Schema.org issue/proposal on GitHub: outline custom vocabulary, request community feedback
5. Add link to Schema.org issue in project README (encourage citation and discussion)
6. Update JSON-LD context with versioning and issue tracker reference
7. Monitor Schema.org discussions for vocabulary standardization opportunities

## Files to Create/Modify
- `docs/SCHEMA-ORG.md` (new) — mapping of unify: to Schema.org, non-standard extensions, rationale
- `site/context.jsonld` — add version and GitHub issue link in context metadata
- `README.md` — add section on Schema.org interoperability
- GitHub repo: create discussion or link to Schema.org proposal

## Dependencies
- Current JSON-LD context validated and finalized
- Understanding of Schema.org extension process (relatively lightweight)

## Effort
S (1-2 days: audit, issue creation, documentation)

## Prep note (2026-12-10)

Agent prep is done: [`docs/SCHEMA-ORG.md`](../SCHEMA-ORG.md) audits the JSON-LD
context and data model against Schema.org (structural problems, per-term
mapping, terms with no match, recommended context changes). A draft community
proposal, framed generically around investigation and network-analysis
datasets, is kept in the private drafts folder. Nothing was filed.

Remaining human steps:

1. ~~Check the terms marked *verify* in `docs/SCHEMA-ORG.md` on schema.org.~~ Done 2026-12-10 against the published vocabulary; ticket 75 applies the result (`archivedAt` valid; `sha256` via `encoding` MediaObject; `recipient` not on MoneyTransfer, so use DonateAction/PayAction).
2. Decide which recommended context changes to make (they touch `site/` and
   `exports.cue`), ideally before filing, so the proposal can point at a
   corrected context.
3. Review the draft proposal, then file it yourself on the Schema.org GitHub
   repository (or the W3C Schema.org community group), from your own account.
4. Add the issue link to README and to the context metadata (steps 5-6 above).
