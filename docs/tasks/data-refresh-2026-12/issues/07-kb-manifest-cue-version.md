# 07 — Fix stale cue_version in .kb manifest

Type: task
Status: done
Blocked by: —

`.kb/manifest.cue` declares `cue_version: "v0.15.4"`, but `cue.mod/module.cue` is at `v0.18.0` on branch `chore/cue-v0.18.0` (commit `43eb967`). Update the manifest to `v0.18.0` on that branch and run `cue vet ./...`.

## Answer

Done on `main` in `6274f93`: `.kb/manifest.cue` declares `cue_version: "v0.18.0"`.
