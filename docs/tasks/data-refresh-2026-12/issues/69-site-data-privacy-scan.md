# 69 — Privacy-scan the built site data

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`scripts/privacy_scan.py` scans tracked files and history, but `site/data/` is build output and gitignored, so the withheld-name class never sees what the site and the data releases actually publish. `check_site_data` (added with the ProPublica/email change) covers ProPublica data, family keys and email-shaped values, not withheld names. The first data release (2026-12-10) was checked by hand: 3 names in the build output, all allowlisted.

- Add a mode to `privacy_scan.py` (or a `just` recipe) that scans a directory of built files, e.g. `site/data/`, with the same withheld-name and secret classes and the same allowlist; counts and file names only.
- Run it in `just check` after `build`, and in the release procedure (`docs/PUBLICATION.md`) before packaging.
- Tests on synthetic build output.

## Done when

- A withheld name in a built `site/data` file fails `just check`; an allowlisted one passes
- The release procedure runs it
- `just check` passes
