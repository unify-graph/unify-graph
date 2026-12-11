# Issue tracker: Local Markdown (`docs/tasks/`)

Issues and specs for this repo live as markdown files in `docs/tasks/`.

## Conventions

- Legacy flat task plans `docs/tasks/001-*.md` … `014-*.md` predate this layout. Leave them in place; they are referenced from `TODO.md` and `docs/tasks/README.md`.
- New work: one feature per directory, `docs/tasks/<feature-slug>/`
- The spec is `docs/tasks/<feature-slug>/spec.md`
- Implementation issues are one file per ticket at `docs/tasks/<feature-slug>/issues/<NN>-<slug>.md`, numbered from `01`, never a single combined tickets file
- **File new tickets with `just new-ticket <slug> --title "Title"`.** It reserves the next free number on the `forgejo/claims` branch (one past the highest number on `forgejo/main` or already reserved; retried if another session reserves first), so two sessions never take the same number, and writes the `needs-triage` stub `NN-<slug>.md` into your working tree with its ticket-table row. `main` is not touched: fill in the stub, triage it, and commit it on a branch (`ticket/NN-<slug>`, or a small `tasks/file-NN` branch if someone else will do the work), and it lands with that branch. A reserved number that never lands leaves a gap; that is fine. Don't pick a number by hand from your checkout.
- Triage state is recorded as a `Status:` line near the top of each issue file (see `triage-labels.md` for the role strings)
- Blocking edges are a `Blocked by: NN, NN` line near the top
- **Start with `just start NN [slug]`.** It refuses when the ticket's worktree exists or another worktree is locked for it, claims the ticket, creates `.claude/worktrees/tNN` on `ticket/NN-<slug>` from `forgejo/main`, locks it (`ticket NN (<CLAIM_AS>)`) and runs `just setup`. Work only in a worktree you started; after landing, `git worktree unlock` it and remove it (ticket 83). For a new ticket, `just start-new SLUG "Title"` reserves the next number and starts it: a reserved ticket is not on `main` yet, so the reservation under your `CLAIM_AS` stands in for the claim, and the stub is written into the new worktree, not the checkout you ran it from (ticket 87).
- **Claim before you start.** Run `just claim NN` before any work on a ticket (agents and humans alike). It records the claim on the `forgejo/claims` branch (an orphan branch, one file per claim, CI skips it), so other sessions see it on their next fetch and `main` never moves for a claim (ticket 53). It refuses if someone else holds the claim or the ticket isn't `ready-for-agent`/`ready-for-human` on `forgejo/main`. `just claims` lists current claims. The ticket's `Status:` on `main` stays as it was: your work branch sets the final status (`Status: done`) and it lands with the work, after which the claim drops out of `just claims`. If you stop early, `just release NN` drops the claim. Set `CLAIM_AS` to a name no other session uses (default `user@host`, which every session on the machine shares). Claiming a ticket already held under your own name is refused, because another session may share that name; pass `just claim NN --resume` only when you are resuming your own earlier claim (ticket 74). The claim commands refuse to run from a checkout whose `scripts/claim_ticket.py` differs from `forgejo/main`'s (ticket 60): update the worktree first (`git merge forgejo/main`).
- **Legacy claims.** Before ticket 53 a claim was `Status: claimed` plus `Claimed-by: NAME (date; was <status>)` on `main`. Those lines still count as claims until the claims branch has a record for the ticket; `just claims-migrate` (dry run) / `just claims-migrate --apply` copies them over. Don't add new ones by hand.
- **The feature README's ticket table is generated** from the ticket files (title heading, `Type:`, `Status:`, `Blocked by:`), between `ticket-table` markers. After adding a ticket or changing one of those lines, run `just ticket-table --fix`; `just check` and the pre-commit hook fail on a stale table. The table shows `main` only; claims are not in it (see `just claims`), so it is deterministic for a given `main`. `just new-ticket` adds the stub's row to your working tree's table. A new feature README gets the table by adding the two marker lines (copy them from `data-refresh-2026-12/README.md`). A merge conflict inside the table needs no hand resolution: take either side, then run `just ticket-table --fix`.
- **Agent brief:** claim first (`just claim NN`), run `just setup` in your worktree (names-file link, shared cache, shared venv; ticket 59), work on a branch `ticket/NN-<slug>`, push the branch to `forgejo`, then land it with `just land` (merges main in, runs `just check` on the merged tree, pushes `HEAD:main`; on failure it stops and leaves the worktree as it was, so chain no cleanup after it). `just worktrees` shows which worktrees are finished. An unpushed branch is invisible to other sessions and lost if the worktree goes.
- Comments and conversation history append to the bottom of the file under a `## Comments` heading
- Tickets are tracked docs and reach the public mirror: word them as in [`public-wording.md`](public-wording.md)
- Add a one-line pointer to each new feature directory in `TODO.md`

## When a skill says "publish to the issue tracker"

Create a new file under `docs/tasks/<feature-slug>/` (creating the directory if needed).

## When a skill says "fetch the relevant ticket"

Read the file at the referenced path. The user will normally pass the path or the issue number directly.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a file with one **child** file per ticket.

- **Map**: `docs/tasks/<effort>/map.md` (the Notes / Decisions-so-far / Fog body).
- **Child ticket**: `docs/tasks/<effort>/issues/NN-<slug>.md`, numbered from `01`, with the question in the body. A `Type:` line records the ticket type (`research`/`prototype`/`grilling`/`task`); a `Status:` line records `claimed`/`resolved`.
- **Blocking**: a `Blocked by: NN, NN` line near the top. A ticket is unblocked when every file it lists is `resolved`.
- **Frontier**: scan `docs/tasks/<effort>/issues/` for files that are open, unblocked, and unclaimed; first by number wins.
- **Claim**: set `Status: claimed` and save before any work.
- **Resolve**: append the answer under an `## Answer` heading, set `Status: resolved`, then append a context pointer (gist + link) to the map's Decisions-so-far in `map.md`.
