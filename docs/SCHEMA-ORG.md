# Schema.org mapping audit

**Updated:** 2026-12-11 · Tickets: [014](tasks/014-schema-org-submission.md), 75 (mappings applied)

Internal audit of the JSON-LD context (`site/data/context.jsonld`, referenced by
`graph.@context` in `exports.cue`) and of the data model in `vocab.cue`, against
Schema.org. Field names only; no entity values.

Schema.org terms here were first taken from the published vocabulary as known
on 2026-12-10. The three terms once marked *verify* were checked against
schema.org's published vocabulary (schemaorg-current-https.jsonld) on
2026-12-10, and ticket 75 applied the result (see [Applied](#applied-ticket-75)).

## Applied (ticket 75)

- **Pinned domain table.** `scripts/schemaorg_domains.json` is a small extract
  of Schema.org release 30.1 (`https://schema.org/version/latest/schemaorg-current-https.jsonld`,
  downloaded 2026-12-11; its sha256 is recorded in the file): for each class the
  repo emits, the class and its superclasses; for each property, its
  `domainIncludes`. `scripts/schemaorg_extract.py` writes it from a downloaded
  copy of the full file, which is not committed. Schema.org is CC BY-SA 3.0;
  the extract carries that licence and the attribution.
- **Check.** `just jsonld-check` (in `just check`) reads the Dataset block in
  `site/index.html`, `site/data/linked_data.jsonld` and `site/data/graph.json`
  (through `context.jsonld`), and fails when a Schema.org property is used on
  a node whose types, with their superclasses, are not in the property's
  domain. An untyped node counts as Thing. Every Schema.org term the context
  maps must be in the extract. Ranges are not checked. Tests:
  `just jsonld-check-test`.
- **Documents and flows as JSON-LD.** `site/data/linked_data.jsonld`
  (`linked_data` in `exports.cue`) holds each document as DigitalDocument
  (Report for `report`) and each flow as an Action, with the mappings in the
  tables below. Node IDs are the bare entity and document IDs, as in
  `graph.json`, so the relative IRIs agree. `documents.json` and `flows.json`
  are unchanged.
- **Context.** Recommendations 1-6 below are made. `nationality` stays local:
  `schema:nationality` is Person-only and some organisations and places carry
  the field. `connections` stays local too: `knows` is Person-only.
- **Dataset markup.** `variableMeasured` lists five per-entity measures from
  `graph.json` (recommendation 7, `scripts/dataset_markup.py`).
- **Open:** recommendation 8 (serve the `@vocab` namespace and version the
  context) needs the site host, not this repository. The amount blocker for
  flows is unchanged.

A draft community proposal based on this audit is kept in the private drafts
folder. It is not in the repository.

## Structural findings (fix these first)

Status after ticket 75: 1, 2, 4 and 6 are fixed in the context; 3 stands
(`entities.json` and `documents.json` stay plain JSON, and documents are
published as JSON-LD in `linked_data.jsonld` instead); 5 is open
(recommendation 8).

1. **The context barely applies to the data it is attached to.** `graph.json`
   declares `"@context": "data/context.jsonld"`, but its nodes use `id` and
   `types`, not `@id` and `@type`. A JSON-LD processor sees no node identifiers
   and no types, and most node fields (`degree`, `gap_count`, …) fall
   through to `@vocab`. The context maps the class names (`Person`, `LawFirm`,
   …), but nothing in `graph.json` is aliased to `@type`, so those mappings are
   never used.
2. **`source` collides.** The context maps `source` to `dcterms:source`
   (provenance). In `graph.json` links and in `flows.json`, `source` is an edge
   endpoint (an entity ID). Read as JSON-LD, every link would claim its origin
   entity as a bibliographic source.
3. **Keyed maps are not node lists.** `entities.json` and `documents.json` are
   objects keyed by ID with no `@context`. JSON-LD needs an `@container: @id`
   (or `@index`) declaration to read them as nodes.
4. **`sameAs` values are bare IDs.** `wikidata` maps to `schema:sameAs` with
   `@type: @id`, but the data holds `Q…` strings, which resolve as relative IRIs
   against the document base. They need the full
   `http://www.wikidata.org/entity/Q…` form, or a non-IRI term such as
   `identifier`.
5. **`@vocab` probably does not dereference.** `https://unify-graph.github.io/schema/`
   is not served by the site, so local terms (`cluster`, `HedgeFund`, the
   metrics) have IRIs nobody can look up. Publishing a small vocabulary page at
   that path, or moving `@vocab` under the site path, fixes it.
6. **`opencorporates` is mapped but unused.** No entity carries an
   `opencorporates` ID today. Other external IDs that are used (`littlesis`,
   `opensanctions`, `courtlistener`, `sec_cik`, `faa`, `epstein_exposed`,
   `epstein_archive`, `rhowardstone`) have no mapping.

## Classes (`@type` tags, `#EntityType`)

| unify term | Current mapping | Closest Schema.org | Fit | Notes |
|---|---|---|---|---|
| `Person` | `schema:Person` | Person | good | |
| `Organization` | `schema:Organization` | Organization | good | |
| `GovernmentOfficial` | `schema:Person` (was GovernmentOrganization until ticket 75) | Person + `jobTitle` / `hasOccupation` | fixed | The tag marks a person who holds office, not an agency |
| `Politician` | `schema:Person` | Person + `jobTitle` / `hasOccupation` | good | Same pattern as `GovernmentOfficial` |
| `Prosecutor` | `schema:Person` | Person + `jobTitle` | good | |
| `LawFirm` | `schema:LegalService` | LegalService (a LocalBusiness) or Organization + `additionalType` | fair | LegalService implies a local storefront business |
| `FinancialInstitution` | `schema:FinancialService` | FinancialService, BankOrCreditUnion | fair | Use BankOrCreditUnion where it is a bank |
| `HedgeFund` | local IRI | Organization + `additionalType` | none | `InvestmentFund` is a FinancialProduct, not an organization |
| `InvestmentFirm` | local IRI | Organization / FinancialService + `additionalType` | none | |
| `ShellCompany` | none | Corporation + `additionalType` | partial | "Shell" is a characterisation, keep it local |
| `ModelingAgency` | none | Organization + `additionalType` | none | |
| `Foundation` | `schema:NGO` | NGO | good | `nonprofitStatus` can carry the 501(c) status |
| `Property` | `schema:Place` | Place; Residence / Accommodation for homes | good | |
| `Aircraft` | `schema:Vehicle` | Vehicle | fair | No Aircraft class; `vehicleIdentificationNumber` or `identifier` for the N-number |
| `CoreNetwork`, `FinancialEnabler`, `LegalProtection`, `Allegations`, `Scheduler`, `Recruiter`, `Fixer`, `Victim`, `Witness`, `Informant` | none | none | **keep local** | Investigative role judgments about people. They are not general vocabulary and should never be proposed as Schema.org terms. If exposed in JSON-LD at all, as local `additionalType` IRIs |

## Entity properties (`#Entity`)

| unify field | Current mapping | Closest Schema.org | Fit |
|---|---|---|---|
| `id` | none | `@id` (alias in context) | good |
| `name` | `schema:name` | name | good |
| `aliases` | none | alternateName | good |
| `description` | `schema:description` | description | good |
| `role` | none | jobTitle (Person), roleName (inside a Role) | good |
| `notes` | none | none; description is the nearest | keep local |
| `cluster` | local | DefinedTerm in a DefinedTermSet, via `additionalType` or `about` | fair; ticket 009 (SKOS) gives the concept scheme |
| `connections` | `schema:knows` | knows is Person→Person only; organizations: `affiliation`, `memberOf`, `member`, `parentOrganization`, `funder` | **partial**: no generic "related to" between any two Things |
| `connection_details.period` / `rel_type` | none | Role (Schema's qualified-relationship pattern: `startDate`, `endDate`, `roleName`) | good pattern, verbose |
| `connection_details.confidence` | none | none | keep local |
| `evidence` | `schema:citation` | `subjectOf` (Thing → CreativeWork) | **better fit**: `citation` is a CreativeWork property, so it doesn't belong on a Person |
| evidence strength values | none | none | keep local |
| `mention_count` | `schema:interactionStatistic` | needs an InteractionCounter object, not an int | **mismatch**; use PropertyValue or keep local |
| `external_ids.*` | `wikidata`, `opencorporates` → sameAs | `sameAs` with full URLs, or `identifier` as PropertyValue with `propertyID` | good once values are IRIs |
| `nationality` | none | nationality (range Country) | good |
| `birth_date`, `death_date` | none | birthDate, deathDate | good |
| `founding_date` | none | foundingDate | good |
| `location.lat` / `lon` / `address` | none | geo (GeoCoordinates `latitude`/`longitude`), address | good |
| `first_appearance`, `last_appearance` | none | none for things; `temporalCoverage` is CreativeWork-only | keep local |
| `sources` | none | none per entity; `isBasedOn` is CreativeWork-only | keep local or use PROV-O |
| `documented` (derived) | none | none | keep local |

## Documents (`#Document`)

| unify field | Closest Schema.org | Fit |
|---|---|---|
| (class) | DigitalDocument / CreativeWork; Report for `report` | good |
| `doc_id` | identifier | good |
| `doc_type` | additionalType or genre | fair; no court-filing, deposition or transcript classes |
| `description` | description | good |
| `summary` | abstract | good |
| `mentions` | mentions | **good**: the inverse of entity `evidence`, and the cleanest link in the model |
| `date` / `year` | dateCreated or datePublished | good |
| `source` | publisher / sourceOrganization (text) | fair |
| `court` | none on CreativeWork; `spatialCoverage` / `publisher` is a stretch | keep local |
| `bates_range` | none | keep local |
| `url` | url | good |
| `mirror.url` | archivedAt (verified 2026-12-10: domain CreativeWork, range URL/WebPage); also `contentUrl` of the `encoding` MediaObject | applied |
| `mirror.snapshot` | none: it is a snapshot label, not a URL, so not archivedAt | local (`ug:mirror_snapshot`) |
| `mirror.sha256` | `sha256` (verified 2026-12-10: domain MediaObject only). The mirror copy is `encoding: {"@type": "MediaObject", "contentUrl": …, "sha256": …}` on the document; the document itself is not typed MediaObject | applied, via `encoding` |
| `mirror.removed_from_origin` | none | keep local |

## Financial flows (`#Flow`)

| unify field | Closest Schema.org | Fit |
|---|---|---|
| (class) | `flow_type` donation → DonateAction, payment → PayAction; every other type (investment, transfer, legal_fee, settlement, unknown) → MoneyTransfer | applied |
| `source` / `destination` | Verified 2026-12-10: `recipient` is **not** on MoneyTransfer (its own properties are `amount` and `beneficiaryBank`; TransferAction adds `fromLocation`/`toLocation`, which take Places). Applied: `agent` = source; `recipient` = destination on DonateAction and PayAction, `participant` = destination on MoneyTransfer. When `paid_to` is set, the recipient or participant is a node named `paid_to` instead of the stand-in destination | applied |
| `amount`, `currency` | amount → MonetaryAmount (`value`, `minValue`, `currency`) | **blocked**: `amount` is display text ("$158M+"), so `value` cannot be numeric. A numeric field plus `minValue` for "+" amounts would fix it. Emitted as local `ug:amount` / `ug:currency` until then |
| `date`, `period` | startTime / endTime | `date` → startTime applied; `period` stays local (`ug:period`) |
| `flow_type` | additionalType, or the Action subtype | fair |
| `evidence` | subjectOf | applied |

## Network-analysis measures (no Schema.org match)

Fields in `graph.json` nodes: `degree`, `cascade_impact`,
`bridge_count`, `bridge_clusters`, `clustering_coeff`,
`cluster_affinity`, `reciprocity_pct`, `inbound_count`, `connection_count`,
`evidence_count`, `evidence_fragility`, `gap_categories`, `gap_count`,
`is_orphan`, `is_cluster_isolated`, `unidirectional_out`; plus `networkx.json`
(betweenness, PageRank, eigenvector, k-core, community).

Schema.org has no class or property for a computed graph measure on an entity.
The closest pattern:

- per entity: `additionalProperty` → PropertyValue with `propertyID` (a local
  IRI per measure), `value`, and `measurementTechnique` naming the algorithm;
- per dataset: `variableMeasured` on the Dataset, listing each measure as a
  PropertyValue with its definition.

Rationale for keeping them local: they are properties of this graph at one
snapshot, not of the entity in the world, and they change with every refresh.
Gap flags (`is_orphan`, `gap_categories`) describe the dataset's own
completeness, which Schema.org does not model at all.

That gap is general, not specific to this project. Investigation and
network-analysis datasets often need (a) computed measures attached to nodes,
(b) per-edge provenance and confidence, and (c) explicit "known unknowns". This
is the proposal's subject.

## Recommended context changes (1-7 made by ticket 75; 8 open)

1. Alias `id` → `@id` and `types` → `@type` in the context, or emit `@id` /
   `@type` in `graph.json`.
2. Rename or scope `source` / `target` on links (`@context` scoped to links) so
   they do not map to `dcterms:source`.
3. Fix `GovernmentOfficial` (Person + jobTitle); drop `opencorporates` until used.
4. Map `evidence` to `schema:subjectOf`, `aliases` to `alternateName`, the
   date fields to `birthDate` / `deathDate` / `foundingDate`.
5. Emit full Wikidata IRIs for `sameAs`; put other IDs under `identifier` as
   PropertyValue. (Applied in the context: `wikidata` values expand against
   `http://www.wikidata.org/entity/` through a scoped `@vocab`. The other IDs
   are not in any JSON-LD file yet.)
6. Replace `mention_count` → `interactionStatistic` with a local term.
7. Add `variableMeasured` and all distributions to the site's Dataset markup.
8. Serve the `@vocab` namespace, and version the context (ticket 014 step 6).

## Human steps

See [ticket 014](tasks/014-schema-org-submission.md).
