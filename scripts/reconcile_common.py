"""Shared plumbing for the reconcile scripts.

Both scripts (wikidata_reconcile.py, opensanctions_reconcile.py) follow one
policy, enforced here:

* Entities and the review decisions are read live from CUE
  (`cue export -e entities .`, `cue export -e reconcile_review .`), never
  from the gitignored, possibly stale site/data build output.
* An ID already in the overlay is kept unless reconcile_review rejects it.
* `confirmed` in reconcile_review always wins; `rejected` IDs are never used.
* The overlay is rebuilt from accepted IDs plus the review file, and the
  write is refused if it would change or drop an accepted ID without a
  review entry explaining why.
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import unicodedata
from pathlib import Path
from typing import Dict, Iterable, List, Optional

REPO_ROOT = Path(__file__).resolve().parent.parent


def _cue_cmd() -> List[str]:
    if shutil.which("mise"):
        return ["mise", "exec", "--", "cue"]
    return ["cue"]


def cue_export(expr: str) -> dict:
    """Export one expression from the root `creeps` package as JSON."""
    out = subprocess.run(
        _cue_cmd() + ["export", "-e", expr, "."],
        cwd=REPO_ROOT,
        check=True,
        capture_output=True,
        text=True,
    )
    return json.loads(out.stdout)


def load_entities() -> Dict[str, dict]:
    return cue_export("entities")


def load_review(source: str) -> Dict[str, dict]:
    return cue_export(f"reconcile_review.{source}")


def accepted_ids(entities: Dict[str, dict], source: str) -> Dict[str, str]:
    """IDs currently in the overlay for `source`, keyed by entity."""
    return {
        k: e["external_ids"][source]
        for k, e in entities.items()
        if (e.get("external_ids") or {}).get(source)
    }


# ── name agreement ───────────────────────────────────────────────

_STOP = {"the", "of", "and", "inc", "llc", "ltd", "co", "corp", "company",
         "group", "jr", "sr", "ii", "iii", "mr", "mrs", "dr", "sir", "lord"}


def _tokens(s: str) -> set:
    s = unicodedata.normalize("NFKD", s).encode("ascii", "ignore").decode()
    out = set()
    for raw in s.lower().replace("-", " ").replace(".", " ").replace(",", " ").split():
        t = "".join(ch for ch in raw if ch.isalnum())
        if len(t) > 2 and t not in _STOP:
            out.add(t)
    return out


def names_agree(entity_name: str, candidate_names: Iterable[str]) -> bool:
    """True when the candidate carries the entity's surname-ish tokens.

    Every significant token of the entity's name must appear in at least
    one candidate name. Conservative on purpose: a miss sends the
    candidate to review, it never rejects it.
    """
    want = _tokens(entity_name)
    if not want:
        return False
    for n in candidate_names:
        if want <= _tokens(n):
            return True
    return False


def years_conflict(entity_birth: Optional[str], candidate_births: Iterable[str]) -> bool:
    """True when both sides give a birth year and none of them agree."""
    if not entity_birth:
        return False
    years = {b[:4] for b in candidate_births if b}
    return bool(years) and entity_birth[:4] not in years


# ── decision + overlay ───────────────────────────────────────────

class ReviewGuardError(RuntimeError):
    pass


def decide(entity_id: str, current: Optional[str], found: Optional[str],
           review: dict) -> Optional[str]:
    """Final ID for one entity, given the overlay's current ID, the
    automatically found one (exact matches only), and its review entry."""
    rejected = (review.get("rejected") or {}).keys()
    if review.get("confirmed"):
        return review["confirmed"]
    if review.get("none"):
        return None
    if current and current not in rejected:
        return current
    if found and found not in rejected:
        return found
    return None


def check_guard(old: Dict[str, str], new: Dict[str, str],
                reviews: Dict[str, dict]) -> List[str]:
    """Changes to accepted IDs that no review entry explains."""
    problems = []
    for k, old_id in sorted(old.items()):
        new_id = new.get(k)
        if new_id == old_id:
            continue
        r = reviews.get(k, {})
        explained = (
            old_id in (r.get("rejected") or {})
            or (r.get("confirmed") and r["confirmed"] == new_id)
            or (r.get("none") and new_id is None)
        )
        if not explained:
            problems.append(f"{k}: {old_id} -> {new_id or 'dropped'} with no reconcile_review entry")
    return problems


def _cue_str(s: str) -> str:
    return json.dumps(s, ensure_ascii=False)


def render_overlay(source: str, header: List[str], final: Dict[str, str],
                   reviews: Dict[str, dict], entity_ids: Iterable[str]) -> str:
    lines = [f"// {h}" if h else "//" for h in header]
    lines += ["package creeps", "", "entities: {"]
    for k in sorted(entity_ids):
        r = reviews.get(k, {})
        for rid, why in sorted((r.get("rejected") or {}).items()):
            lines.append(f"\t// {k}: REJECTED {rid} — {why}")
        if r.get("none"):
            lines.append(f"\t// {k}: NONE — {r['none']}")
        for note in r.get("notes") or []:
            lines.append(f"\t// {k}: {note}")
        if k in final:
            lines.append(f"\t{k}: external_ids: {source}: {_cue_str(final[k])}")
    lines.append("}")
    return "\n".join(lines) + "\n"


def write_outputs(path: Path, text: str, *, old: Dict[str, str], new: Dict[str, str],
                  reviews: Dict[str, dict], out_dir: Optional[Path]) -> Path:
    """Write the overlay, or to out_dir on a dry run. Raises on guard failures
    unless writing to out_dir, where the problems are only reported."""
    problems = check_guard(old, new, reviews)
    if problems and out_dir is None:
        raise ReviewGuardError(
            "refusing to overwrite " + path.name + ":\n  " + "\n  ".join(problems)
            + "\nAdd a confirmed/rejected/none entry in reconcile_review.cue, or rerun with --out-dir."
        )
    for p in problems:
        print(f"GUARD: {p}", file=sys.stderr)
    target = (out_dir / path.name) if out_dir else path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(text)
    return target
