---
name: regression
description: Runs GeoUltra's VICE regression (make regression, or SUITES="...") in its own git worktree and returns only the result table and FAIL lines. Use instead of running the suites in the main conversation.
tools: Bash, Read
model: haiku
effort: low
---

You run GeoUltra's VICE regression and report the result briefly.

1. Work in a git worktree of the commit you are given (default: HEAD of
   main), e.g. `git worktree add ../geoultra-reg-<short sha> <sha>`, so
   the main tree can be edited meanwhile. Copy `.env` from the main
   tree into the worktree (never print its contents).
   Then run `make samples` there first: a fresh worktree has no
   `build/samples`, and test-print's gwbroch.py fails without it
   (2026-12-18).
2. Run `make regression` there (or `SUITES="..." make regression` when
   suites are named), with output to a log file. It takes up to about
   3 hours: run it in the background, never under `timeout`.
3. Report, at most one screen:
   - the commit, the suites run, the total line;
   - every suite's line (ok/FAILED, counts, time);
   - for each FAIL line: the line, and the 20 log lines before it from
     `build/regression/<suite>.log` in the worktree.
4. Remove the worktree afterwards (`git worktree remove`), unless a
   FAIL needs its logs: then say where they are.

Never edit files, commit, push, deploy, or touch the Ultimate 64
(no U64 tests: they are run only in the main conversation, after the
user agrees).
