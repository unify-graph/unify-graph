# 71 — Complete the site Dataset markup

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

The site's Schema.org `Dataset` JSON-LD (site/index.html) is what Google Dataset Search indexes. The ticket 013 audit (docs/PUBLICATION.md) found gaps: only 2 of the ~14 published files are listed as `distribution`, and there is no `version` or `dateModified`.

- List every published file in `site/data/` as a `DataDownload` (contentUrl, encodingFormat, name), generated from the data rather than hand-kept if practical.
- Add `version`, `dateModified`, `license` (CC BY 4.0 URL), `creator` (project identity only), and a link to the latest GitHub Release.
- Validate the result (structure check in a test; note how to run Google's Rich Results test by hand).

## Done when

- The markup lists every published file and carries version, dateModified, license and the release link
- A test fails if a published file is missing from the markup
- `just check` passes
