#!/usr/bin/env python3
"""LittleSis API enrichment for Person-type entities.

Queries the LittleSis API to retrieve entity relationships and board/donation
information for individuals in the Epstein network.

littlesis_ids.cue is rebuilt under the policy in reconcile_common.py, from
reconcile_review.littlesis in reconcile_review.cue:

  1. `confirmed` wins; `rejected` IDs are never used (they are dropped from
     the search results before matching, which also breaks namesake ties);
     `none` means the entity is not searched and gets no ID.
  2. An ID already in littlesis_ids.cue is kept.
  3. Entities with neither are searched under their name and each alias, and
     the shared matcher (scripts/_match.py) picks; ties are refused.

The write is refused if it would change or drop an accepted ID without a
review entry. --out-dir writes outputs elsewhere instead (dry run).

Usage:
  python3 scripts/littlesis_enrich.py                  (queries littlesis.org)
  python3 scripts/littlesis_enrich.py --no-search      (apply review only, no network)
  python3 scripts/littlesis_enrich.py --out-dir /tmp/ls-dry

LittleSis API docs:
  https://littlesis.org/api

No authentication required. Rate-limited to 1.5s between requests.
"""
import argparse
import json
import subprocess
import sys
import time
import urllib.error
import urllib.request
import urllib.parse
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import _match  # noqa: E402
import reconcile_common as rc  # noqa: E402

SOURCE = "littlesis"
CUE_OVERLAY = rc.REPO_ROOT / "littlesis_ids.cue"
RESULTS_FILE = rc.REPO_ROOT / "scripts" / "littlesis_results.json"

API_BASE = "https://littlesis.org/api"
ENTITY_SEARCH = f"{API_BASE}/entities/search"
RELATIONSHIPS = f"{API_BASE}/entities/{{id}}/relationships"

UA = "unify-graph/1.0 (Epstein network research)"

# Rate limit: be respectful
RATE_LIMIT_SECONDS = 1.5


def api_get(url):
    """GET a JSON endpoint, return parsed dict or None on error."""
    try:
        req = urllib.request.Request(url, headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=15) as resp:
            return json.loads(resp.read())
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        print(f"  ERROR: HTTP {e.code}: {e.reason}", file=sys.stderr)
        return None
    except Exception as e:
        print(f"  ERROR: {e}", file=sys.stderr)
        return None


def search_littlesis(name):
    """Search LittleSis for entities matching name."""
    params = urllib.parse.urlencode({"q": name})
    url = f"{ENTITY_SEARCH}?{params}"
    data = api_get(url)
    if data and "data" in data:
        # Normalize: flatten attributes into top-level for matching
        results = []
        for item in data["data"]:
            attrs = item.get("attributes", {})
            results.append({
                "id": item.get("id") or attrs.get("id"),
                "name": attrs.get("name", ""),
                "blurb": attrs.get("blurb", ""),
                "primary_ext": attrs.get("primary_ext", ""),
                "types": attrs.get("types", []),
                "start_date": attrs.get("start_date"),
                "end_date": attrs.get("end_date"),
            })
        return results
    return []


def _party(url):
    """(id, name) from a LittleSis entity URL such as
    https://littlesis.org/person/469307-James_B_Zamzow."""
    slug = (url or "").rstrip("/").rsplit("/", 1)[-1]
    lsid, _, name = slug.partition("-")
    return lsid, name.replace("_", " ")


def normalize_relationship(item):
    """One /entities/{id}/relationships item, flattened. `entity` is the
    entity1 URL and `related` the entity2 URL; their slugs carry the names."""
    attrs = item.get("attributes", {})
    return {
        "id": item.get("id") or attrs.get("id"),
        "description": " ".join((attrs.get("description") or "").split()),
        "description1": attrs.get("description1", ""),
        "description2": attrs.get("description2", ""),
        "category_id": attrs.get("category_id"),
        "entity1_id": attrs.get("entity1_id"),
        "entity2_id": attrs.get("entity2_id"),
        "entity1": _party(item.get("entity")),
        "entity2": _party(item.get("related")),
        "start_date": attrs.get("start_date"),
        "end_date": attrs.get("end_date"),
        "amount": attrs.get("amount"),
    }


def get_relationships(entity_id):
    """First page (up to 100) of relationships for a LittleSis entity ID."""
    data = api_get(RELATIONSHIPS.format(id=entity_id))
    if data and "data" in data:
        return [normalize_relationship(item) for item in data["data"]]
    return []


def search_all_names(entity):
    """Search LittleSis for the entity's name and each alias; dedupe by ID."""
    seen, out = set(), []
    for i, q in enumerate(_match.entity_names(entity)):
        if i:
            time.sleep(RATE_LIMIT_SECONDS)
        for r in search_littlesis(q):
            if r["id"] not in seen:
                seen.add(r["id"])
                out.append(r)
    return out


# LittleSis relationship categories kept as notable: positions (board seats,
# founder, director, executive, trustee, officer), memberships, donations and
# ownership. Checked against live API data 2026-12-09.
NOTABLE_CATEGORIES = {1: "Position", 3: "Membership", 5: "Donation", 10: "Ownership"}


def extract_notable_relationships(relationships, ls_id):
    """Notable relationships of entity `ls_id`, each naming the other party."""
    notable = []
    for rel in relationships:
        kind = NOTABLE_CATEGORIES.get(rel.get("category_id"))
        if not kind:
            continue
        other = rel["entity1"] if str(rel.get("entity2_id")) == str(ls_id) else rel["entity2"]
        notable.append({
            "type": kind,
            "target": other[1] or "Unknown",
            "description": rel.get("description", ""),
            "ls_id": other[0] or None,
        })
    return notable


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out-dir", type=Path, help="dry run: write outputs here instead of the repo")
    ap.add_argument("--no-search", action="store_true",
                    help="skip littlesis.org; only apply the review file to the existing overlay")
    args = ap.parse_args()

    # Load entities (name + aliases) and review decisions live from CUE
    try:
        entities = _match.load_entities()
        reviews = rc.load_review(SOURCE)
    except (FileNotFoundError, subprocess.CalledProcessError) as e:
        print(f"ERROR: cue export failed: {e}", file=sys.stderr)
        sys.exit(1)
    old = rc.accepted_ids(entities, SOURCE)

    # Person entities are searched (to stay within rate limits); any entity
    # with an ID or a confirmed review decision is kept in the overlay.
    targets = {k: e for k, e in entities.items()
               if "Person" in (e.get("@type") or {}) or k in old or reviews.get(k, {}).get("confirmed")}

    final = {}
    matches = {}
    no_match = []
    errors = []

    if not args.no_search:
        print(f"Querying LittleSis for {len(targets)} entities...\n")

    for key in sorted(targets.keys()):
        entity = targets[key]
        name = entity["name"]
        r = reviews.get(key, {})
        rejected = set((r.get("rejected") or {}).keys())

        # Review decision or an ID already in the overlay: no matching needed.
        pick = rc.decide(key, old.get(key), None, r)
        if args.no_search:
            if pick:
                final[key] = pick
            continue
        if r.get("none"):
            print(f"  {key}: NONE ({r['none']})")
            continue

        sys.stdout.write(f"  {key}: {name} ... ")
        sys.stdout.flush()

        try:
            results = [x for x in search_all_names(entity) if str(x.get("id")) not in rejected]
            time.sleep(RATE_LIMIT_SECONDS)

            if pick:
                kept = [x for x in results if str(x.get("id")) == pick]
                best_match = kept[0] if kept else {"id": pick, "name": name}
                ratio = 1.0
            else:
                # Shared matcher: name + aliases, no top-1 on ties (LittleSis
                # lists namesakes, e.g. two "Donald Trump" records).
                best_match, ratio, competing = _match.best_result(entity, results)
                if not best_match:
                    no_match.append(key)
                    print(f"AMBIGUOUS {competing}" if competing else "NO MATCH")
                    continue
                pick = rc.decide(key, old.get(key), str(best_match.get("id")), r)
                if not pick:
                    no_match.append(key)
                    print("NO MATCH")
                    continue
            final[key] = pick

            ls_name = best_match.get("name", name)
            ls_url = f"https://littlesis.org/person/{pick}"

            sys.stdout.write(f"-> {ls_name} (ID {pick}, ratio: {ratio:.2f}) ... ")
            sys.stdout.flush()

            # Get relationships
            rels = get_relationships(pick)
            time.sleep(RATE_LIMIT_SECONDS)

            # Extract notable relationships
            notable = extract_notable_relationships(rels, pick)

            matches[key] = {
                "name": name,
                "littlesis_id": pick,
                "littlesis_url": ls_url,
                "littlesis_name": ls_name,
                "match_ratio": round(ratio, 4),
                "relationship_count": len(rels),
                "notable_relationships": notable[:10],  # Top 10 for readability
            }

            print(f"OK -- {len(rels)} rels, {len(notable)} notable")

        except Exception as e:
            # A failed lookup never drops an accepted ID from the overlay.
            if pick:
                final[key] = pick
            errors.append((key, str(e)))
            print(f"ERROR: {e}")

    header = [
        "External identifiers -- LittleSis IDs for entity enrichment.",
        "Generated by scripts/littlesis_enrich.py; do not edit by hand.",
        "Review decisions live in reconcile_review.cue and are copied here as comments.",
    ]
    text = rc.render_overlay(SOURCE, header, final, reviews, entities.keys())
    try:
        overlay = rc.write_outputs(CUE_OVERLAY, text, old=old, new=final, reviews=reviews,
                                   out_dir=args.out_dir)
    except rc.ReviewGuardError as err:
        print(f"\nERROR: {err}", file=sys.stderr)
        return 2

    added = sorted(set(final) - set(old))
    dropped = sorted(set(old) - set(final))
    changed = sorted(k for k in set(final) & set(old) if final[k] != old[k])
    print(f"\nOverlay: {len(final)} IDs (+{len(added)} -{len(dropped)} ~{len(changed)}) -> {overlay}")
    for k in added:
        print(f"  + {k}: {final[k]}")
    for k in dropped:
        print(f"  - {k}: {old[k]}")
    for k in changed:
        print(f"  ~ {k}: {old[k]} -> {final[k]}")

    if args.no_search:
        return 0

    # Write results JSON
    output_data = {
        "matches": matches,
        "no_match": no_match,
        "errors": errors,
        "timestamp": datetime.now(tz=timezone.utc).isoformat(),
        "entity_count": len(targets),
        "matched_count": len(matches),
        "no_match_count": len(no_match),
        "error_count": len(errors),
    }
    results_path = (args.out_dir / RESULTS_FILE.name) if args.out_dir else RESULTS_FILE
    with open(results_path, "w") as f:
        json.dump(output_data, f, indent=2)

    print(f"\nDone: {len(matches)} matched, {len(no_match)} no match")
    if no_match:
        print(f"No match: {', '.join(no_match[:10])}")
        if len(no_match) > 10:
            print(f"  ... and {len(no_match) - 10} more")
    if errors:
        print(f"\nErrors ({len(errors)}):")
        for key, err in errors[:5]:
            print(f"  {key}: {err}")
        if len(errors) > 5:
            print(f"  ... and {len(errors) - 5} more")

    print(f"\nOutput: {results_path}")

    # Summary table
    if matches:
        hdr = f"{'Entity':<25} {'LS ID':<8} {'LS Name':<30} {'Rels':>6} {'Notable':>8}"
        print(f"\n{hdr}")
        print("-" * 77)
        for key in sorted(matches.keys()):
            m = matches[key]
            ent = key[:24]
            ls_id = m["littlesis_id"]
            ls_name = m["littlesis_name"][:29]
            rels = m["relationship_count"]
            notable = len(m["notable_relationships"])
            print(f"{ent:<25} {ls_id:<8} {ls_name:<30} {rels:>6} {notable:>8}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
