# 100 — Register the vendored land outline (Natural Earth) as a source

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`site/vendor/land-110m.json` (world-atlas 2.0.2, Natural Earth data, public domain) draws the Geo Map's land outline. It is listed in `site/vendor/README.md` but is not registered in `.kb/sources.cue` or described in `docs/sources/README.md`, as CLAUDE.md asks of every external source.

Register it (role: reference or display data; licence ISC for the package, public domain for the Natural Earth data; attribution Natural Earth), or record in ADR-009's terms why a display asset is not a source. Decide the same for the vendored libraries (d3, topojson) if the answer covers them.

## Done when

- The land outline is registered, or the decision not to register display assets is recorded
- `just kb-vet` and `just check` pass

## Comments

**2026-12-12:** Registered as SRC-029. No existing source role fit a file the site only draws, so the schema gains one role, `display` (a vendored file the site draws; it adds no entity, ID or citation), with `exempt: "no-overlay"` because nothing sweeps it. Schema tests cover a display source passing, an unknown role failing, and a display source without an exemption failing. Licence facts: the vendored file is byte-identical to `land-110m.json` in the world-atlas 2.0.2 npm package, whose package.json and LICENSE say ISC; the package README says the data is Natural Earth 4.1.0; Natural Earth's terms of use say all its map data is public domain and suggest the credit "Made with Natural Earth". That credit is now in all six attribution lists, and the source has a row in the sources table and the GLOSSARY lists the new role. d3 (ISC) and topojson (BSD-3-Clause) are code, not data, so they are not sources; `site/vendor/README.md` says so and keeps their licences. Possible follow-up: both licences ask that the copyright and permission notice travel with copies, and the minified files carry only the copyright line.
