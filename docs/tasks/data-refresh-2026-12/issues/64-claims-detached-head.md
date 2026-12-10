# 64 — claim and claims fail silently on a detached checkout

Type: task
Status: wontfix
Blocked by: —

Spec: [spec.md](../spec.md)

## What

False alarm (2026-12-10). `just claim N` looked like it failed silently and `just claims` looked empty, but both work: the refusal reason ("ticket N is claimed by ...") is printed, and `just claims` lists claims. The caller had piped the output through `tail -1`, which kept only just's final "error: Recipe failed" line. No change needed.

## Done when

- Nothing to do (wontfix)
