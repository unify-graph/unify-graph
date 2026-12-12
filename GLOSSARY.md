# Unify Graph

A curated investigation model of the Epstein network: a small set of hand-checked entities, their connections, and the documents that support them, enriched from external sources.

## Graph

**Entity**:
A person or organisation admitted to the curated graph, with a cluster, connections and evidence.
_Avoid_: node, record, subject

**Alias**:
Another name under which an entity appears in a source (a former title, a maiden name, a full legal name).
_Avoid_: nickname, AKA

**Connection**:
An asserted relationship between two entities. Supported only when a document backs it.
_Avoid_: edge, link, relationship (when meaning the graph fact)

**Document**:
A registered, individually addressable primary-source item (EFTA page range, court filing, transcript) that evidence can point to.
_Avoid_: file, record

**Evidence citation**:
A reference from an entity, connection or flow to a document. Counts only if the document is registered.
_Avoid_: source, reference, mention

**Dangling citation**:
An evidence citation whose document is not registered.

**Documented entity**:
An entity with at least one evidence citation that resolves to a registered document. An **undocumented entity** has none, and is still part of the graph.
_Avoid_: verified, confirmed, sourced

## Intake

**Source**:
An external dataset or service registered in the source registry, with a fixed role.
_Avoid_: feed, provider, database

**Corpus**:
The underlying body of primary documents that one or more sources are derived from (e.g. the DOJ EFTA release).

**Extraction**:
One source's structured reading of a corpus. Two extractions are independent if produced by different parties, even when they read the same corpus.

**Source role**:
What a source may contribute: *ID overlay*, *evidence*, *candidate feed*, *mirror*, *extraction* (corroborates candidates only, ADR-013), *lead* (internal only: ranks what to examine; nothing from it is committed or published, ticket 67), *display* (a vendored file the site draws, such as the map's land outline; it adds no entity, ID or citation, ticket 100), or a combination.

**ID overlay**:
A source's contribution limited to external identifiers on existing entities.
_Avoid_: enrichment (too broad)

**Candidate feed**:
A source allowed to propose new entities. Other sources may only corroborate.

**Mirror**:
A source that holds copies of another source's documents. It adds no facts, only alternate locations and removal signals.
_Avoid_: backup, archive (when meaning the role)

**Sweep**:
One run of matching a source against the graph's entities and aliases.
_Avoid_: scrape, crawl, sync

**Lead**:
A hint from a source we may use internally but not publish (non-commercial licence). It points at where to look but does not count as an extraction.
_Avoid_: tip, signal

**Candidate**:
A name from a candidate feed that is not an existing entity or alias, awaiting review.
_Avoid_: untracked entity, lead

**Possible duplicate**:
A pending candidate whose name fuzzy-matches an entity's name or alias (e.g. one letter apart), marked `possible_duplicate_of`. A reviewer either adds the name as an alias of that entity or keeps it apart as its own candidate (ticket 57). An exact or alias match is not a candidate at all.
_Avoid_: near-duplicate, fuzzy match (for the record)

**Promotion**:
A candidate becoming an entity after passing the promotion rule and human review.
_Avoid_: ingestion, import

**Excluded class**:
A category of name that is never promoted, whatever its score (e.g. victims who have not publicly self-identified).

**Defunct source**:
A source whose access point no longer works. Its existing ID overlay is kept frozen.
_Avoid_: dead source, deprecated source
