# 100 — Register the vendored land outline (Natural Earth) as a source

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`site/vendor/land-110m.json` (world-atlas 2.0.2, Natural Earth data, public domain) draws the Geo Map's land outline. It is listed in `site/vendor/README.md` but is not registered in `.kb/sources.cue` or described in `docs/sources/README.md`, as CLAUDE.md asks of every external source.

Register it (role: reference or display data; licence ISC for the package, public domain for the Natural Earth data; attribution Natural Earth), or record in ADR-009's terms why a display asset is not a source. Decide the same for the vendored libraries (d3, topojson) if the answer covers them.

## Done when

- The land outline is registered, or the decision not to register display assets is recorded
- `just kb-vet` and `just check` pass
