---
name: openspec-autoship
description: >-
  Run an OpenSpec change end to end with safe commit and push checkpoints. Use when
  the user invokes /openspec-autoship or requests OpenSpec implementation with commits
  and pushes.
allowed-tools: Bash(openspec:*), Bash(git:*), Bash(gh:*), Bash(powershell:*)
license: MIT
compatibility: Requires openspec CLI and Git.
metadata:
  author: auto-commit-agent
  version: "1.3"
---

# OpenSpec Autoship

One-shot autonomous execution pipeline: the task-selection, instruction-reading
and implementation loop of **`openspec-apply-change`**, with the safety gate,
staging rules and commit discipline defined in this file.

## Autonomy contract

Normal invocation authorizes task-only checkpoint commits, pushes to the verified
feature branch and a ready-for-review PR into the base branch (`main` unless
`--base` selects another). Proceed without repeated
approval. Respect platform controls. If a platform rejects an operation, stop
and report it without rerouting through another tool or agent.

## Input

```
/openspec-autoship [change-name] [--base <branch>] [--dry-run] [--no-push]
```

- `change-name` (optional): the OpenSpec change to apply. If omitted, infer from
  conversation context or auto-select when exactly one active change exists. If
  truly ambiguous, run `openspec list --json` and ask once — this is the only
  sanctioned early pause.
- `--base <branch>` (optional): the branch the change branch starts from and
  its PR targets, such as an integration branch for a series of changes.
  Resolve the base in this order: the `--base` value, then the base recorded
  for a reused change branch (`git config --get branch.<change-branch>.openspecBase`),
  then `main`. If `--base` and a recorded base disagree, stop: this is a
  branch check failure.
- `--dry-run`: run the full workflow but stop short of `git commit` / `git push`;
  print the commits and pushes that would have been made.
- `--no-push`: commit locally at checkpoints but skip all pushes.

Mode flags override every phase. Dry-run skips commits and all remote writes.
No-push allows local commits only.

## Phase 1 — Select the Change

Follow `openspec-apply-change` step 1 exactly:

- If a name is provided, use it.
- Otherwise infer from context, or auto-select if only one active change exists.
- Only if ambiguous: `openspec list --json` and ask the user once.

Announce the selected change, branch, base and mode after preflight.

## Phase 2 — Preflight Safety Gate

Run once before the first task, and re-verify cheaply before each checkpoint.

### 1. Repository root

```bash
git rev-parse --show-toplevel
```

If this fails, stop: "Not in a Git repository." (hard blocker)

### 2. Branch check

```bash
git branch --show-current
```

Resolve the base (see Input). Fetch origin and verify the base:

- `origin/<base>` exists. A base that exists only locally is accepted only
  with `--dry-run` or `--no-push`, because a PR cannot target it.
- The base is not the change branch itself.
- A local `<base>` branch, if present, is not ahead of `origin/<base>`, so no
  unpushed base commits leak into the change's PR.

The base may be a protected branch such as `main`, because it only receives a
PR and is never pushed to. Stop when any check fails.

From the clean base branch or clean `main`, require HEAD to match its origin
counterpart and verify the change name is a valid, unprotected branch name
unused locally, remotely and in other worktrees. Create it with
`git switch --no-track -c <change-name> origin/<base>` before editing (the
local `<base>` in a local-only mode when no origin branch exists), then record
the base with `git config branch.<change-name>.openspecBase <base>`. Stop on a
dirty starting branch or collisions. Reuse a suitable checked-out change
branch, including in a worktree, and take its base from that record. Never
switch an unrelated branch.

### 3. Repository state

```bash
git status --short --branch
```

Note any **pre-existing dirty files that are unrelated to the change**. These
belong to the user — never stage, commit, or push them. If a pre-existing
modification overlaps a file a task must edit, record that file in the report
and stage only the task-specific hunks via explicit paths (or, if hunks are
inseparable, treat it as a hard blocker for that task only).

### 4. Upstream

Before implementation, every commit and every push, verify the selected feature
branch with `git branch --show-current`. Stop on detached HEAD, branch changes,
protected destinations (including `main`, `master`, `release/*`, `hotfix/*` and
`prod/*`), ambiguous ownership or unrelated commits. Verify the fetch and all
push URLs of origin identify the intended repository. Check branch remote and
merge configuration even if the tracking ref is missing. Accept only an unset
upstream or `origin/<branch>` matching the local name. Stop on unsafe redirects,
mirror configuration or mismatches. Never retarget an unsafe upstream.

Use `git push --no-follow-tags -u origin HEAD:refs/heads/<branch>` on first push
and omit `-u` thereafter. Apply the same checks and explicit destination when
delegating. Never push in either local-only mode.

### 5. Secret scan (before every commit)

Review the to-be-staged diff for secrets and credentials: API keys, tokens,
passwords, private keys, connection strings, `.env` contents. If found in
files not intended to hold them, that task is a hard blocker. Legitimate
fixture/test credentials clearly marked as such in test fixtures are allowed.

## Phase 3 — Apply Loop (openspec-apply-change steps 2–6)

Follow `openspec-apply-change` exactly for the mechanics:

1. `openspec status --change "<name>" --json` — understand the schema.
2. `openspec instructions apply --change "<name>" --json` — get contextFiles,
   progress, task list, `context`, and `operationGuidance`. Handle
   `blocked` / `all_done` states the same way that skill does.
3. Read every context file listed in `contextFiles` before implementing.
4. For each pending task:
   - Announce which task is being worked on.
   - Make the code changes — minimal and scoped to the task.
   - Run available project checks (see Phase 4).
   - Mark the checkbox in the tasks file: `- [ ]` → `- [x]`.
   - Commit AND push the checkpoint (Phase 4).
   - Continue to the next task.

Keep the apply-loop guardrails: only mark `- [x]` when the task's behavior is
fully implemented; never silently narrow or defer specified behavior.

## Phase 4 — Checkpoint Commit + Push

After each completed task (or tightly-coupled task group), run the commit-push
sequence, and proceed when the gate passes.

When this skill runs in OpenCode and the `shipper` subagent is available,
delegate the commit and push operations after the parent has staged and verified the checkpoint.
Pass the requested mode (`commit-only`, `commit-and-push`, or `push-only`),
current branch, upstream state, and the `$openspec-autoship` authorization
context. For commit modes, also pass the exact staged path allowlist and exact
commit message. The parent owns implementation, task checkboxes, checks,
staging, and scope review; the shipper only verifies staged checkpoints,
commits them, and pushes when requested. Wait for the shipper's commit hash
and push result before continuing. The shipper is optional: when it is not
installed or exposed by the session, announce direct mode and perform the same
verified commit and push sequence with Git yourself. Missing shipper alone is
not a blocker. This fallback does not waive any safety gate, check, path
allowlist, or platform permission. If a shipper that was invoked refuses the
checkpoint or its checks fail, report the blocker rather than retrying directly.
The parent handles push rejections under step 5 in either mode.

### 1. Stage explicit paths only

```bash
git add <explicit-file-paths-from-this-task>
```

- **Never** `git add -A` or `git add .`.
- Stage only files touched for this task, plus the tasks-artifact checkbox update.
- Never stage: `local.properties`, `.env*`, `node_modules/`, `dist/`, `build/`,
  `out/`, `.gradle/`, `.idea/workspace.xml`, or anything ignored by `.gitignore`.
- Checkbox updates in the tasks file ARE staged — they belong to the change.

### 2. Verify staged diff

```bash
git diff --cached --check
git diff --cached --stat
```

`--check` failures (whitespace/conflict markers) must be fixed before committing.

### 3. Commit

With an available shipper, ask it to commit the already staged files using the
exact message and path allowlist. In direct mode, recheck the staged paths
against that allowlist, then run `git commit -m "<exact-message>"` yourself.

Conventional, lowercase imperative. Derive the type from the task:

- `feat: add reaction ingestion to orchestrator`
- `fix: handle monitor retry cancellation`
- `test: cover sync status failure`
- `docs: update openspec task notes`
- `refactor: simplify error handling`
- `chore: update dependencies`

Scope is optional: `feat(orchestrator): add reaction ingestion`.

### 4. Push immediately

Use the verified explicit push from Phase 2 in both direct and delegated mode.

With `--no-push`, use `commit-only` or commit directly without pushing. With
`--dry-run`, do not call `shipper` or run commit/push; report intent only.

### 5. Push rejection handling

If `git push` is rejected because the remote is ahead, in either mode:

1. Run `git pull --no-rebase origin <branch>` (merge, never rebase — history must not be rewritten).
2. If the merge auto-resolves cleanly: re-run any affected checks,
   stage and verify the merge checkpoint, then commit and push through the
   selected mode. Continue autonomously.
3. If conflicts require judgment: hard blocker — report exactly which files
   conflict and stop. **Never** `git push --force` or `--force-with-lease`.

## Phase 5 — Completion

After the last task (or when `instructions apply` reports `all_done`):

1. Ensure the working tree contains no unstaged task work (unrelated
   pre-existing files may remain untouched).
2. If a push is still needed and `--no-push` or `--dry-run` was not specified,
   delegate a `push-only` request to the available shipper or push directly
   in direct mode (a no-op if already pushed at the last checkpoint).

Only in normal mode after the final successful push, verify the remote head
matches local HEAD and `origin/<base>` still exists. Query open PRs in the
origin repository by exact head repository, branch and the resolved base.
Stop on ambiguity, a failed lookup, or an open PR from this branch into a
different base. Reuse a matching ready PR, mark a matching draft ready with
`gh pr ready <number>`, or create one ready for review with
`gh pr create --base <base> --head <branch>` only when none exists. Use the repository template, issue, change summary and
actual validation results. Verify readiness and report the URL. Never merge a
PR or enable auto-merge. A human merges after required checks pass.

On failure report the pushed branch, hash and error. Retry only this handoff,
starting with the lookup even after an uncertain creation result. With
`--dry-run` or `--no-push`, perform no remote writes, including PR creation,
edits or readiness changes. Report the local outcome instead.

Report checkpoints and untouched files. Suggest archiving separately.

```
## Autoship Complete

**Change:** <change-name>
**Branch:** <branch> → origin/<branch>
**Base:** <base> (PR target)
**Progress:** N/N tasks complete ✓

### Shipped Checkpoints
- <hash> <type>: <message>
- <hash> <type>: <message>

### Left Untouched (pre-existing)
- <file>: <why>

Next: archive with `/opsx:archive` when ready.
```

## Pause Conditions (exhaustive)

Pause only for:

- Failed safety, validation, branch, destination or PR handoff checks.

- Change selection genuinely ambiguous (ask once, then continue).
- Task unclear, implementation reveals a design issue, or a task needs work
  beyond the spec — same pause rules as `openspec-apply-change`.
- Secrets detected in a task's diff.
- Pre-existing user changes inseparably overlapping a task's files.
- Merge conflicts after a push rejection that cannot auto-resolve.
- The execution platform blocks an authorized commit or push. Report the exact refusal
  and do not retry through another route.
- openspec CLI reports `blocked` and the missing artifact is not part of this run.
- User interrupts.

A pause must always state: what blocked, what was already committed/pushed
(with hashes), and the exact remaining tasks. Invoking this skill already
authorizes the commits, pushes and PR, so don't pause to ask for commit or push
permission, branch selection, or whether it's a good time to push.

## Guardrails

- **Never** force-push, delete branches, or push tags.
- **Never** amend, squash, or rebase committed work.
- **Never** stage unrelated or pre-existing changes.
- **Never** stage secrets, credentials, or ignored build artifacts.
- **Never** rewrite history, including via rebase during pull.
- **Always** review the diff content before staging.
- **Always** run the checks in [the README](../../../README.md#run-the-required-checks)
  that apply to the task before committing; on failure, fix forward if
  the fix is within the task's scope, otherwise pause as a hard blocker.
- Push after each checkpoint commit in normal mode.
- **Always** report hashes and the final summary.

## Fluid Workflow Integration

Like `openspec-apply-change`, this skill can be invoked on a partially applied
change: it picks up remaining tasks, checkpoints-and-pushes each one, and
finishes with a final push and PR handoff in normal mode. Prior commits by other skills are left untouched.
