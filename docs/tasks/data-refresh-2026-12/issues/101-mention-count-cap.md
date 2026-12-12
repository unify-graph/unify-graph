# 101 — Confirm the 1,000 cap on mention counts with DugganUSA

Type: task
Status: ready-for-agent
Blocked by: —

Spec: [spec.md](../spec.md)

## What

21 entities have `mention_count` of exactly 1000 and only 2 exceed it. The values have been in the data since the first commit and their origin is not recorded. The sweep inferred a result cap in the DugganUSA search and the site now shows them as "1,000+" (`site/js/core.js`), but the cap was never confirmed.

Confirm with the source (API documentation or one query for a known high-count name) whether 1000 is a cap. If it is, record it in `docs/sources/README.md` and keep "1,000+"; consider storing capped values as a flag instead of the number. If it is not, drop the "1,000+" display.

## Done when

- The cap is confirmed or ruled out, with the evidence noted here
- Site text and `docs/sources/README.md` match the finding
