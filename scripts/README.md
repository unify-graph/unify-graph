# Scripts

Python scripts in this directory build, analyze, validate, sweep, reconcile, and publish the CUE model.

- `analyze.py`: NetworkX analysis and undirected graph exports.
- `*_sweep.py`: source-to-entity or source-to-document sweeps.
- `test_*.py`: focused unittest modules for repository behavior.
- `check_*.py`: generated-output, source, privacy, parity, and count validators.
- `claim_ticket.py`, `start_ticket.py`, `ticket_table.py`, `land.py`, and `worktrees.py`: ticket and worktree automation.
- `publish_preflight.py`, `private_terms.py`, and publication helpers: public-mirror safeguards.
- `entity_pages.py`, `ftm_export.py`, `toon_export.py`, and `dataset_markup.py`: static and data exports.
- `jsonld_check.py` and `schemaorg_extract.py`: Schema.org domain check over the published JSON-LD, against the pinned extract `schemaorg_domains.json`.

Generated sweep data belongs in the shared cache or is ignored by `.gitignore`. Do not add names
from `.kb/candidates.local.cue` to scripts or fixtures unless they are synthetic.
