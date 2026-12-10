# Shared cache root

The sweep scripts keep downloads and extracted text in caches that are slow or rate-limited to rebuild: the DOJ OCR corpus (0.63 GB), CourtListener (about an hour cold), and Exposed and SEC (rate-limited). All worktrees share one copy (ticket 42).

## Where it lives

| Path | What |
|------|------|
| `$UNIFY_CACHE_DIR` | The shared root. Defaults to `~/.cache/unify-graph`. Mode 700, because some caches hold Oversight PDFs and OCR text. |
| `$UNIFY_CACHE_DIR/<name>/` | One directory per cache: `courtlistener`, `doj-ocr`, `doj-rescan`, `duggan-names`, `exposed`, `faa`, `irs990`, `oversight`, `propublica`, `rhowardstone`, `sec`, `senate-finance`. |
| `$UNIFY_CACHE_DIR/conflicts/<worktree>-<UTC time>/` | Files that `cache-link` found in a worktree which differ from the shared copy. They are kept for review. |
| `.cache` | A gitignored symlink to the root, one per worktree. Paths such as `.cache/venv/bin/python3` keep working. |

`scripts/_cache.py` resolves the root for every script (`_cache.cache_dir("sec")`). Set `UNIFY_CACHE_DIR` the same way for `just` and for the scripts, or they will disagree. Generated `.cue` headers still say `.cache/<name>/`; they never contain the resolved path.

## Setup (once per worktree)

```bash
just cache-link
just cache-status
```

`cache-link` is idempotent and prints paths and counts only:

- With no `.cache` in the worktree, it creates the root (mode 700) and links `.cache` to it.
- With a real `.cache/` directory, it merges it into the root file by file:
  - A file the root lacks is moved there. The mtime is kept, and the Oversight sweep uses it as the retrieval date.
  - A file that is byte-identical to the root's copy, compared in full, is removed from the worktree. This is the only deletion, and it is a verified duplicate.
  - A file that differs is moved to `conflicts/<worktree>-<time>/` and reported. The root's copy stays in use.
  - Once the worktree directory is empty, it is replaced by the link. If anything is left, the command exits 1 and does not link.
- When `.cache` is a symlink to another worktree's `.cache`, it is left alone and the command exits 1. Run `cache-link` in that worktree first, then here again. The chained link then resolves to the root and is made direct.
- When the root's mode cannot be set to 700 (for example on `/mnt/*`), it warns.

Until a worktree is linked, a script whose cache exists only in that worktree's real `.cache/<name>` uses that directory and prints a warning. An unlinked worktree therefore never re-fetches silently. When the root already has that cache, the root's copy is used and a warning says that the worktree's copy is not used until `cache-link` merges it.

Two worktrees running the same sweep at the same time now share one directory. `faa_registry.py` recreates `faa/extract/`, and downloads write `.part` files, so run a given sweep in one worktree at a time.

A venv moved into the root (`.cache/venv`) still runs as `.cache/venv/bin/python3`, but pip's entry-point scripts keep their old paths. Recreate the venv once with `python3 -m venv "$UNIFY_CACHE_DIR/venv"` if you need `pip`.

## Status

`just cache-status` prints one row per cache: size, file count, newest file date (UTC) and a pin check. It exits 1 when a pin does not match. It then lists other worktrees whose `.cache` is still a real directory, with what each holds and which caches exist only there (ticket 62). Run `just cache-link` in those worktrees to move their caches into the root.

| Cache | Check |
|-------|-------|
| `doj-ocr` | Manifest and every file against `_doj_ocr.PINS` at the pinned dataset revision |
| `doj-rescan` | The release asset against `doj_rescan_mirror.DIGEST` |
| `oversight` | `HOUSE_OVERSIGHT_009.csv` against `house_oversight_sweep.LOAD_FILE["sha256"]`. The PDFs are not pinned. |
| `exposed`, `rhowardstone` | Each data file against the sha256 in its own provenance sidecar. The sidecar is written at fetch time, so this check detects corruption, not a changed upstream. |
| others | `no pin` |

Never `cat` cache files into logs or tickets. Some hold document text.
