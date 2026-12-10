# Wording in tracked files

Everything tracked here can end up on the public GitHub mirror. Write tracked files for that reader.

- **Tracked docs describe what the tooling does**: commands, checks, data model, decisions about the code. Not why a particular person or organisation was contacted, or what they said.
- **Text for outside readers lives in the private drafts folder** outside the repository, never in the repository: letters, emails, support requests, replies.
- **Ticket comments state results and decisions**: what changed, what was checked, what is left, and who decided. How a run went (which flags were tried, what was undone, workarounds) stays in the session or in chat (ticket 83).
- **Don't describe private repositories, incidents or contacts.** Refer to them generically ("a private repository", "an earlier leak", "the maintainer") or not at all. Tickets and commit messages count as tracked docs.

`just publish-github` and the GitHub pre-push hook enforce part of this: `scripts/publish_verify.sh` refuses the publish when any file in the published tree contains a term from the private wordlist `private-terms.txt` in the publish rules dir (ticket 73). It reports `file:line` and a count, never the term. Reword the line; don't add the term anywhere tracked to explain the hit. The wordlist itself never enters the repository.
