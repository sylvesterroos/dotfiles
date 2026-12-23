# Vendored pstack skills

The skills in this directory are copied from the pstack plugin
(https://github.com/cursor/plugins, `pstack/skills`) at revision
6e5454d3122958dd6a90e7299668a37cf2440ec3 (2026-12-20) and adapted
for the harness-neutral skill root `~/.agents/skills`, which several agent
CLIs read, not just Cursor. They are vendored as plain files instead
of fetched so they can be edited freely. To refresh from upstream, diff
this tree against the pinned revision and re-apply the local edits below.

## Local edits

Upstream texts assume Cursor: slash commands, the Task subagent tool, and
model routing through `~/.cursor/rules/pstack-models.mdc`. These files
were changed to keep the method intact while working in any harness:

- **how**: the Task-tool spawn line is generalized to "this harness's
  subagent mechanism".
- **arena**: runner and judge selection now reads "strong, fast models, at
  least two, preferring different vendors where the harness offers them"
  instead of Cursor model slugs and the `pstack-models.mdc` routing file.
- **interrogate**: the same treatment for its model-selection line, which
  pointed at the `interrogate reviewers` line of `pstack-models.mdc`.
  Its description triggers are broadened locally to the review moments
  that occur in practice (review and re-review requests, review-fix
  loops, and the check before calling non-trivial work done); the
  concrete routing list lives in Autolith global fact 329LC83.
- **show-me-your-work**: the transcript-audit step names Cursor's
  `agent-transcripts` layout and is generalized to "wherever this harness
  keeps the record of this conversation". The poteto-mode subagent
  reference is dropped.
- **benchmark-checklist**: the "Other perf material" section, which only
  pointed at poteto-mode's perf playbooks, is removed.

## Unresolved citations

Two vendored skills still name siblings that are not vendored here: `why`
(named as a companion by **blast-radius**) and `laziness-protocol`
(named in prose by **arena**). Their one-line gist travels inline with
the citing text, so they read fine as named concepts. Vendor those skills
too if you want every citation to resolve to a file.
