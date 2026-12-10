# 75 — JSON-LD context: apply verified schema.org mappings

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

From ticket 014's prep. The three mappings `docs/SCHEMA-ORG.md` marked *verify* were checked on 2026-12-10 against schema.org's published vocabulary (`https://schema.org/version/latest/schemaorg-current-https.jsonld`, domain and range of each property). Apply the result to the JSON-LD context and the site's Dataset/entity markup:

- **Document mirrors:** `archivedAt` is valid on any CreativeWork. Use it for `mirror.url` / `mirror.snapshot`.
- **Mirror hash:** `sha256` is defined only on MediaObject. Emit the mirror copy as `encoding: {"@type": "MediaObject", "contentUrl": …, "sha256": …}` on the document; don't type the document as MediaObject.
- **Flows:** `recipient` is not a MoneyTransfer property. Map donation flows to DonateAction and payment flows to PayAction (`agent` = source, `recipient` = destination). Keep MoneyTransfer (`agent`, `participant`, `amount`) only for transfers with no such type. The numeric-amount blocker in `docs/SCHEMA-ORG.md` is unchanged.
- Apply the other context changes `docs/SCHEMA-ORG.md` recommends, if they are still open.

**Coordinate with ticket 71 (Dataset markup):** check `just claims` and that ticket's branch first, and don't edit the same markup in parallel. The community proposal for ticket 014 stays unfiled; that is the maintainer's decision.

## Done when

- The context and markup use only properties whose schema.org domain includes the emitted type (a test or check over the generated JSON-LD, using a pinned copy of the vocabulary's domain table)
- `docs/SCHEMA-ORG.md` reflects the applied mappings
- `just check` passes
