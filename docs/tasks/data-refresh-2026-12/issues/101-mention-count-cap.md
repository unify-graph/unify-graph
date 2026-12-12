# 101 — Confirm the 1,000 cap on mention counts with DugganUSA

Type: task
Status: done
Blocked by: —

Spec: [spec.md](../spec.md)

## What

21 entities have `mention_count` of exactly 1000 and only 2 exceed it. The values have been in the data since the first commit and their origin is not recorded. The sweep inferred a result cap in the DugganUSA search and the site now shows them as "1,000+" (`site/js/core.js`), but the cap was never confirmed.

Confirm with the source (API documentation or one query for a known high-count name) whether 1000 is a cap. If it is, record it in `docs/sources/README.md` and keep "1,000+"; consider storing capped values as a flag instead of the number. If it is not, drop the "1,000+" display.

## Done when

- The cap is confirmed or ruled out, with the evidence noted here
- Site text and `docs/sources/README.md` match the finding

## Comments

**2026-12-12:** Not a cap. The ten cached DugganUSA name-query responses each carry `totalHits` with no limit, total-cap or paging field, and the values run from 862 to 16,421; nine of the ten are above 1,000. Each response returns 20 rows in `hits` even though 25 were requested, so 20 is the page size and it does not limit `totalHits`. That was conclusive, so the API documentation was not fetched and no live query was made. Changes: `fmtMentions` in `site/js/core.js` now shows the number as stored (no "1,000+"), the methods page no longer says the index stops at 1,000, the "1000+ hits." text is removed from two entity notes, and the DugganUSA row in `docs/sources/README.md` records the finding. Open: the 21 entities stored at exactly 1000 still have no recorded origin (perhaps an older method or a placeholder) and now show as "1,000". Refreshing them is a follow-up and is not done here.
