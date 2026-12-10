# 89 — UK Companies House for UK organisations

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

UK Companies House publishes company records, filings and officer appointments under the Open Government Licence, with a free API (key required) and bulk company data.

- Register the source in `.kb/sources.cue` (ID overlay plus evidence; licence OGL v3; attribution Companies House) with script and overlays.
- A sweep for UK organisations in the graph: company number, status, incorporation and dissolution dates, registered filings as documents where relevant.
- Officer appointments: only link officers who are already person entities, matched conservatively (name plus a corroborating field); never publish officers' residential addresses, dates of birth or other personal details, and add these fields to the site-data guard. Others go to a review list, not the graph.
- If the API key is needed, read it from an env file outside the repository and never print it; if none is available, use the bulk company data only and record that officers are deferred.

## Done when

- Source registered; UK organisations carry company numbers and dated facts
- No personal details of officers in published data (enforced by the site-data guard)
- `just check` passes
