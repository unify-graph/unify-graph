# 85 — Site smoke test in just check and CI

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

`just site-smoke` (ticket 83) runs on the maintainer's machine now that its browser libraries are installed. Make it part of `just check` and CI, and have it check one thing ticket 67 changed: a foundation with an IRS EIN (`external_ids.ein`) shows its Form 990 panel.

## Done when

- `just check` runs `site-smoke` after `build`
- CI installs Playwright and Chromium (with its system libraries) and runs `just site-smoke`
- `site-smoke` fails when a foundation with an EIN has no Form 990 panel

## Comments

**2026-12-10.** Done. Locally: 23 entity types selected, the Form 990 panel found, no page or console errors.
