# 71 — Complete the site Dataset markup

Type: task
Status: done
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

## Comments

**2026-12-10:** Done. `scripts/dataset_markup.py` owns the `distribution`, `version`, `dateModified`, `license`, `creator` (project identity only) and `isAccessibleForFree` fields of the Dataset JSON-LD in `site/index.html`. `distribution` has one `DataDownload` per file in the built `site/data/` (14 files; media type from the extension, an unknown extension is an error) plus the release zip as a `DataDownload` on GitHub Releases. Version and date come from new `version` / `date-released` lines in `CITATION.cff`, not the build clock, so rebuilding leaves `site/index.html` unchanged. `just dataset-markup` (in `just check` and Forgejo CI, after the build) fails when a built file is missing from the markup, a listed file was not built, or an owned field is stale; `--fix` regenerates them. `just dataset-markup-test` covers these cases on synthetic input, plus JSON parsing and required fields. The deploy workflows now also run `ftm_export.py`, so every listed file is deployed. docs/PUBLICATION.md describes the check, the release step and how to run Google's Rich Results Test by hand. Tested: `just build`, then `just check`.
