# 75 — JSON-LD context: apply verified schema.org mappings

Type: task
Status: done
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

## Comments

**2026-12-11:** Applied. Documents and flows are now published as Schema.org JSON-LD in `site/data/linked_data.jsonld` (`linked_data` in `exports.cue`): documents as DigitalDocument (Report for reports), with `archivedAt` for a mirror URL and the mirror hash in an `encoding` MediaObject (`contentUrl`, `sha256`); flows as PayAction (payments) or DonateAction (donations) with `agent` and `recipient`, and every other flow type as MoneyTransfer with `agent` and `participant`. When `paid_to` is set it is the recipient or participant. Amounts stay local terms (the numeric blocker stands). The mirror snapshot label is not a URL, so it stays local. `context.jsonld` takes recommendations 1-6: `id`/`types` aliased to `@id`/`@type`, link `source`/`target` scoped away from `dcterms:source`, GovernmentOfficial/Politician/Prosecutor as Person, `opencorporates` dropped, `evidence` as `subjectOf`, `aliases` and the date fields mapped, Wikidata IDs expanded to full entity IRIs, `mention_count` and `connections` local. `nationality` stays local because some organisations and places carry it. The Dataset markup gains `variableMeasured` (recommendation 7). `just jsonld-check` (in `just check`) checks all of it against `scripts/schemaorg_domains.json`, a small extract of Schema.org release 30.1 (CC BY-SA 3.0) written by `scripts/schemaorg_extract.py`; tests in `just jsonld-check-test`. Recommendation 8 (serving the `@vocab` namespace) needs the site host and is still open. Schema.org is not registered in `.kb/sources.cue`: it is a reference vocabulary, not a data source, and none of the source roles fits.
