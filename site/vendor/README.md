# Vendored libraries

Served from this directory so the site makes no request to another host on load.

| File | Package | Version | Licence |
|---|---|---|---|
| `d3.v7.min.js` | d3 | 7.9.2 | ISC |
| `topojson.v3.min.js` | topojson | 3.0.2 | BSD-3-Clause |
| `land-110m.json` | world-atlas | 2.0.2 | ISC (Natural Earth data, public domain) |

Copied unmodified from the npm packages (`d3/dist/d3.min.js`, `topojson/dist/topojson.min.js`, `world-atlas/land-110m.json`). To update, replace the file and this table together. `scripts/site_smoke.py` fails if a page requests another host while loading.
