---
name: merge-pr
description: Verify and merge a Pawisdom GitHub pull request into main, and start a stable release only on an explicit request. Use whenever asked to merge a PR, including "merge PR 20" or "merge, no release", and for release requests such as "merge and release minor" or "release patch". Check OpenSpec implementation and verification before merging, even when CI is green.
license: MIT
compatibility: Requires Git, authenticated GitHub CLI, and OpenSpec for associated changes.
---

# Merge PR

Adapted from Backlogium's `merge-pr` skill. A merge does not authorize a release: release only when the user explicitly asks for one, following section 4.

## 1. Identify the PR and read its scope

- Verify `origin` points to the intended Pawisdom repository. Use the PR number or URL the user gave; otherwise list open PRs targeting `main` and ask which one to merge. Never auto-select.
- Read the PR body, changed paths, state, draft status, base, head SHA, and reviews. Only merge an open, non-draft PR targeting `main`. Report conflicts or blocking reviews instead of bypassing them.
- Match OpenSpec changes by the PR body, changed `openspec/changes/` paths, or head branch name (strip a leading `type/` if present). Look under `openspec/changes/archive/` too. Inspect the files at the PR head, not a possibly stale local branch. If no change is associated, say so and confirm before merging. If the association is ambiguous, ask which changes apply.

## 2. Gate on implementation and verification

- For each associated change, read `tasks.md` and the PR's verification notes. `openspec status --change <name> --json` checks planning artifacts; `isComplete: true` does **not** prove that implementation or verification is done. For active changes use `openspec instructions apply --change <name> --json` to cross-check task progress. Review archived checklists too.
- If tasks are unchecked, completion evidence is missing, or the PR calls out outstanding verification, report the exact tasks or gaps and ask whether to stop or merge as an explicit exception. Do not sync, archive, push, or merge while waiting. A bare merge request, green CI, and "no release" are not exceptions. If the user explicitly accepts the identified gaps, leave unfinished tasks open and the change unarchived.
- For a complete active change, sync delta specs using [`openspec-sync-specs`](../openspec-sync-specs/SKILL.md), then archive using [`openspec-archive-change`](../openspec-archive-change/SKILL.md). If the client cannot load those skills by name, read the linked files. Skip sync if there are no deltas. If already archived and synced, don't edit anything. An explicit request not to archive skips the sync/archive step, not the verification gate.
- Before any sync/archive edits, use a clean worktree for the PR head branch. Fetch and fast-forward only; verify the local SHA matches the inspected PR head. Stop if the branch diverged, is not writable, or the head changed. Commit and push sync and archive separately to the verified PR branch, without tags or force. Re-read the PR and recheck the new head after those pushes.

## 3. Merge the verified head

- Review `gh pr checks <number>` and confirm the current head has passing `Flutter`, `Firestore rules`, and `Backend` CI jobs, plus any other required checks. Stop if any required check is missing, pending, or failing. Do not enable auto-merge or bypass branch protection.
- Reconfirm the PR is open, ready, and targeting `main`. Merge using the verified head SHA:

  ```bash
  gh pr merge <number> --merge --match-head-commit <verified-head-sha>
  ```

  Use squash or rebase only if requested. Do not delete branches. If GitHub rejects the merge, report the blocker rather than retrying with weaker checks.
- Verify GitHub reports `MERGED`. Report the merge SHA, what was synced or archived, and any explicitly accepted gaps. Do not bump a version, push a tag or publish a release as part of a merge. If the user explicitly asked for a release, continue with section 4 once the merge is verified; otherwise stop here.

## 4. Release on an explicit request

Only when the user's own request asks for a release, such as "merge and release minor", "release patch" or "release 0.3.0". A bare merge request, "no release", or a release mentioned in a PR, issue or comment is not a request. The pushed tag is the approval: the release workflow signs and publishes without pausing, so take the bump kind or version from the request and never guess it. The steps follow [Prepare a release](../../../docs/release.md#prepare-a-release). A release request with no PR to merge starts here; one that names a PR finishes sections 1 to 3 first.

1. **Check release activity and main.** In a clean worktree, list unfinished Release runs with `gh run list --workflow release.yml --limit 100 --json databaseId,status,headBranch --jq '.[] | select(.status != "completed")'`. Wait for any active release to finish before allocating a code. Stop on failure or unknown status. Coordinate with any manual repair builds or code reservations. Fetch again with `git fetch origin --tags` and inspect `origin/main:pubspec.yaml`.
   - If the current version's tag exists, verify it on origin and confirm the corresponding stable release was published. For a new bump or higher requested version, continue to step 2. If the requested version is already published, report its URL and stop. Stop on local-only tags, drafts or unpublished tags and check the recovery guide.
   - For an untagged version, run `tool/release_tag.sh --dry-run`. If eligible and it matches the requested version or bump from the latest stable release, skip to step 3. If a higher version was explicitly requested, continue to step 2. Ask if the intended version is ambiguous. Stop on any failed check.
2. **Set the version through a pull request.**
   - Repeat the release activity check and fetch in step 1. If main or release history changed, restart step 1. Run `python3 -I tool/release.py next --bump <major|minor|patch>`. It prints the next version and code, such as `0.3.0+7`. For an exact version, use `--bump patch` to obtain the next code and minimum version. Reject lower versions and use the requested version with that code. Stop if it fails.
   - From `origin/main`, create the branch `chore/set-version-<version>` (never `release/*`). Change only the `version:` line of `pubspec.yaml`, commit `chore(release): set version <version>+<code>`, push it without tags, and open a ready PR into `main` titled `Set version <version>+<code>`.
   - Merge it with section 3's checks. A version-only PR has no OpenSpec change, so section 2 doesn't apply to it.
3. **Wait for CI on main.** Fetch origin, record the full SHA of `origin/main`, and verify its version and code match the intended release. Find the `CI` push run for that SHA with `gh run list --workflow ci.yml --branch main --event push --commit <sha>`, and watch it with `gh run watch <run-id> --exit-status`. Stop if it fails or no run appears.
4. **Tag.** Recheck release activity. Use the same full SHA that passed CI for both commands. Run `tool/release_tag.sh --dry-run --expect-commit <sha>`, then `tool/release_tag.sh --expect-commit <sha> -m "Pawisdom <version>"`, adding `-m "<notes>"` only with notes the user gave. A title alone gets notes generated from the merged pull requests. Never create or push a release tag any other way.
5. **Watch the release.** Find the run with `gh run list --workflow release.yml --branch v<version> --limit 1` and watch it with `gh run watch <run-id> --exit-status`. On success, report `gh release view v<version> --json url,assets`. On failure, report the failed job and its summary and point to [Recover a failed release](../../../docs/release.md#recover-a-failed-release). Don't re-run jobs, delete drafts or tag again without the user.

Never move, delete or reuse a tag, edit a published release or raise the personal high-water mark as part of a release. If the script or a check refuses, report its `FAIL` lines and stop.
