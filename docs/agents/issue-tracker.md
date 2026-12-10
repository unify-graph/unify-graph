# Issue tracker: Local Markdown (`docs/tasks/`)

Issues and specs for this repo live as markdown files in `docs/tasks/`.

## Conventions

- Legacy flat task plans `docs/tasks/001-*.md` … `014-*.md` predate this layout. Leave them in place; they are referenced from `TODO.md` and `docs/tasks/README.md`.
- New work: one feature per directory, `docs/tasks/<feature-slug>/`
- The spec is `docs/tasks/<feature-slug>/spec.md`
- Implementation issues are one file per ticket at `docs/tasks/<feature-slug>/issues/<NN>-<slug>.md`, numbered from `01`, never a single combined tickets file
- **File new tickets with `just new-ticket <slug> --title "Title"`.** It commits a `needs-triage` stub with the next free number straight to `forgejo/main` (retrying if another session files first), so two sessions never take the same number. Pull, then fill in the stub. Don't pick a number by hand from your checkout.
- Triage state is recorded as a `Status:` line near the top of each issue file (see `triage-labels.md` for the role strings)
- Blocking edges are a `Blocked by: NN, NN` line near the top
- **Claim before you start.** Run `just claim NN` before any work on a ticket (agents and humans alike). It sets `Status: claimed` plus a `Claimed-by:` line on `forgejo/main` directly, so other sessions see it on their next fetch; it refuses if someone else holds the claim or the ticket isn't `ready-for-agent`/`ready-for-human`. `just claims` lists current claims. When you finish, set the final status (`done`) in the merge; if you stop early, `just release NN` restores the previous status. Set `CLAIM_AS` to name the session (default `user@host`).
- **The feature README's ticket table is generated** from the ticket files (title heading, `Type:`, `Status:`, `Blocked by:`), between `ticket-table` markers. After adding a ticket or changing one of those lines, run `just ticket-table --fix`; `just check` and the pre-commit hook fail on a stale table. `just claim`/`release` refresh it in their own commit. A new feature README gets the table by adding the two marker lines (copy them from `data-refresh-2026-12/README.md`). A merge conflict inside the table needs no hand resolution: take either side, then run `just ticket-table --fix`.
- **Agent brief:** claim first (`just claim NN`), work on a branch `ticket/NN-<slug>`, and push the branch to `forgejo` before reporting the work as done. An unpushed branch is invisible to other sessions and lost if the worktree goes.
- Comments and conversation history append to the bottom of the file under a `## Comments` heading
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
