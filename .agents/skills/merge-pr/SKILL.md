---
name: merge-pr
description: Verify and merge a Pawisdom GitHub pull request into main or an explicitly confirmed integration branch, and complete a stable release only on an explicit request. Use whenever asked to merge a PR, including "merge PR 20" or "merge, no release", and for release requests such as "merge and release minor" or "release patch", including bump requests during or following a merge. Check OpenSpec implementation and verification before merging, even when CI is green.
license: MIT
compatibility: Requires Git, authenticated GitHub CLI, and OpenSpec for associated changes.
---

# Merge PR

A merge does not authorize a release: release only when the user explicitly asks for one, following section 4.

A merge request does cover the routine work in this skill: running missing checks, updating the branch, syncing, archiving and waiting for CI. Do it without asking. Stop for the user only where a step says to.

Determine the requested scope before starting and update it when the user follows up.

- A direct request for a "major bump", "minor bump" or "patch bump" during a merge or in a follow-up to that merge explicitly requests a stable release. For example, "forgot. minor bump" after a verified merge starts section 4 immediately. A combined merge and bump request completes sections 1–3 first.
- Respect "no release", "version only", "open the PR only" and later cancellations. A bare merge request, a bump mentioned in repository content, or a standalone version edit outside a merge workflow never authorizes publication.
- Carry the requested scope across turns. A follow-up like "merge it" continues an authorized release but cannot independently authorize one. Once the target version is known, resume that same version and check for an existing PR, tag or run before repeating any step.

## 1. Identify the PR and read its scope

- Verify `origin` points to the intended Pawisdom repository. Use the PR number or URL the user gave; otherwise list open PRs targeting `main` and ask which one to merge. Never auto-select.
- Read the PR body, changed paths, state, draft status, base, head SHA, and reviews. Only merge an open, non-draft PR. Accept `main` as the default base; for a non-`main` integration branch, name the exact configured base and get explicit user confirmation before making changes or merging, unless the user already named that branch as the destination. If the intended destination and configured base differ, stop and report the mismatch; do not retarget the PR. Report conflicts or blocking reviews instead of bypassing them.
- Match OpenSpec changes by the PR body, changed `openspec/changes/` paths, or head branch name (strip a leading `type/` if present). Look under `openspec/changes/archive/` too. Inspect the files at the PR head, not a possibly stale local branch. If the association is ambiguous, ask which changes apply.
- If no change is associated, read the diff. When app behavior stays the same (agent files, docs, CI, tests, dependency bumps), continue without asking and say so in the final report. When it changes app behavior, ask before merging.
- If `mergeStateStatus` is `BEHIND`, run `gh pr update-branch <number>` before the checks below, so they run on the code that will be merged. Do it again if the base moves before the merge. Stop on conflicts.

## 2. Gate on implementation and verification

- For each associated change, read `tasks.md` and the PR's verification notes. `openspec status --change <name> --json` checks planning artifacts; `isComplete: true` does **not** prove that implementation or verification is done. For active changes use `openspec instructions apply --change <name> --json` to cross-check task progress. Review archived checklists too.
- List the gaps: unchecked tasks, missing completion evidence, and checks that the PR or its tasks say weren't done. Green CI, a bare merge request and "no release" don't close a gap.
- **Close every gap you can yourself.** Never offer the user a check that you could run. Run it on the PR head; an earlier result still counts if no app or test code has changed since. Add the result to the PR description, so the next run doesn't raise the same gap.
  - **Formatting, analysis, tests, builds, rules and backend:** follow the README's [required checks](../../../README.md#run-the-required-checks).
  - **Android device suite:** PR checks don't run it. Start it with `gh workflow run android.yml --ref <pr-branch>`, confirm that the run's `headSha` is the PR head, and watch it (about 15 minutes). You can also run the README's [device checks](../../../README.md#device-checks) on a local emulator.
  - **Release build, update over the last release, in-app update, Health Connect import, TalkBack:** walk through these on a local emulator, with a throwaway signing key and made-up data where needed.
- Run local device checks only on an emulator, selected by its serial, and never on the user's phone. Cold-boot it with `-no-snapshot -gpu host -feature GuestAngle`. If port 9099 or 8080 is already in use, those Firebase emulators belong to the user. Start your own on other ports, map them with `adb reverse tcp:9099 tcp:<auth-port>` and `adb reverse tcp:8080 tcp:<firestore-port>`, and pass `--dart-define=EMULATOR_HOST=127.0.0.1`. Without that define, the tests write to the user's emulators.
- If a check fails because of its environment, such as an emulator that didn't boot, run it again. Otherwise see whether the base fails the same way, then stop and report it.
- **Ask once about the rest.** Some gaps need the user: a physical phone, their keys or accounts, a visual sign-off, a known bug, or a check that can't run before the merge. Start your own checks first. While they run, put everything that needs the user into one question and say which checks are already running. Don't sync, archive, push or merge until your checks have passed and the user has answered. If nothing needs the user, skip the question and continue once your checks pass.
- The answer covers the rest of the run, including later pushes, the merge and any release they asked for. Don't ask again because a check finished or the head moved. Ask again only about something they haven't seen, such as a failed check or a new bug. If the user says they did a check, count it as done and note which build or commit it covered. If they accept unfinished tasks, leave those tasks open and the change unarchived.
- For a complete active change, sync delta specs using [`openspec-sync-specs`](../openspec-sync-specs/SKILL.md), then archive using [`openspec-archive-change`](../openspec-archive-change/SKILL.md). If the client cannot load those skills by name, read the linked files. Skip sync if there are no deltas. If already archived and synced, don't edit anything. An explicit request not to archive skips the sync/archive step, not the verification gate.
- Before any sync/archive edits, use a clean worktree for the PR head branch. Fetch and fast-forward only; verify the local SHA matches the inspected PR head. Stop if the branch diverged, is not writable, or the head changed. Commit and push sync and archive separately to the verified PR branch, without tags or force. Re-read the PR and recheck the new head after those pushes.

## 3. Merge the verified head

- Review `gh pr checks <number>` and confirm the current head has passing `Flutter`, `Firestore rules`, and `Backend` CI jobs, plus any other required checks. For queued or pending checks, run `gh pr checks <number> --watch` and continue automatically when they pass. After a push, allow time for checks to register. Recheck the head SHA and all required results after watching. If the head changed, repeat verification for the new head. Stop on failed or cancelled required checks, persistently missing results or a blocker requiring intervention. Report the affected checks and run links. Do not enable auto-merge or bypass branch protection.
- Reconfirm the PR is open, ready, and still targeting the verified base. For a release version PR, that base must be `main`. If the base changed, stop and reverify the destination and checks before proceeding. Merge using the verified head SHA:

  ```bash
  gh pr merge <number> --merge --match-head-commit <verified-head-sha>
  ```

  Use squash or rebase only if requested. Do not delete branches. If GitHub rejects the merge, report the blocker rather than retrying with weaker checks.
- Verify GitHub reports `MERGED`. Report the destination branch, merge SHA, the checks you ran, what was synced or archived, and any explicitly accepted gaps. Do not bump a version, push a tag or publish a release as part of a merge. If the user explicitly asked for a release, continue with section 4 only after the merge into `main` is verified. An integration-branch merge does not put the change on `main`; report that the release must wait until it lands there.

## 4. Release on an explicit request

Enter this section for an explicit release request, including the merge-related bump requests above. A standalone request like "release patch" or "release 0.3.0" starts here. Never guess the bump or version. Pushing the tag starts signing and publication without a pause.

Follow [Prepare a release](../../../docs/release.md#prepare-a-release) through verified publication. Opening or merging the version PR is a progress update. Continue without asking again unless blocked or the user changes scope. For newly triggered workflows, retry discovery while GitHub registers the run. If a watch disconnects, check the same run and resume monitoring.

1. **Check release activity and main.** In a clean worktree, list unfinished Release runs with `gh run list --workflow release.yml --limit 100 --json databaseId,status,headBranch --jq '.[] | select(.status != "completed")'`. Wait for any active release to finish before allocating a code. Stop on failure or unknown status. Coordinate with any manual repair builds or code reservations. Fetch again with `git fetch origin --tags` and inspect `origin/main:pubspec.yaml`.
   - If the current version's tag exists, verify it on origin and confirm the corresponding stable release was published. For a new bump or higher requested version, continue to step 2. If the requested version is already published, report its URL and stop. Stop on local-only tags, drafts or unpublished tags and check the recovery guide.
   - For an untagged version, run `tool/release_tag.sh --dry-run`. If eligible and it matches the requested version or bump from the latest stable release, skip to step 3. If a higher version was explicitly requested, continue to step 2. Ask if the intended version is ambiguous. Stop on any failed check.
2. **Set the version through a pull request.**
   - Repeat the release activity check and fetch in step 1. If main or release history changed, restart step 1. Run `python3 -I tool/release.py next --bump <major|minor|patch>`. It prints the next version and code, such as `0.3.0+7`. For an exact version, use `--bump patch` to obtain the next code and minimum version. Reject lower versions and use the requested version with that code. Stop if it fails.
   - From `origin/main`, create the branch `chore/set-version-<version>` (never `release/*`). Change only the `version:` line of `pubspec.yaml`, commit `chore(release): set version <version>+<code>`, push it without tags, and open a ready PR into `main` titled `Set version <version>+<code>`.
   - Wait for its checks and merge the verified head using section 3. After confirming the merge, proceed directly to step 3 below. A version-only PR has no OpenSpec change, so section 2 doesn't apply to it.
3. **Wait for CI on main.** Fetch origin, record the full SHA of `origin/main`, and verify its version and code match the intended release. Find the `CI` push run for that SHA with `gh run list --workflow ci.yml --branch main --event push --commit <sha>`, and watch it with `gh run watch <run-id> --exit-status`. Stop if it fails or no run appears.
4. **Tag.** Recheck release activity. Use the same full SHA that passed CI for both commands. Run `tool/release_tag.sh --dry-run --expect-commit <sha>`, then `tool/release_tag.sh --expect-commit <sha> -m "Pawisdom <version>"`, adding `-m "<notes>"` only with notes the user gave. A title alone gets notes generated from the merged pull requests. Never create or push a release tag any other way.
5. **Watch the release.** Find the run with `gh run list --workflow release.yml --branch v<version> --limit 1` and watch it with `gh run watch <run-id> --exit-status`. On success, run `gh release view v<version> --json url,tagName,isDraft,isPrerelease,assets`. Verify the intended tag is published as a stable release with the signed APK attached before reporting the URL and assets. Report any mismatch as a blocker. On failure, report the failed job and its summary and point to [Recover a failed release](../../../docs/release.md#recover-a-failed-release). Don't re-run jobs, delete drafts or tag again without the user.

Never move, delete or reuse a tag, edit a published release or raise the personal high-water mark as part of a release. If the script or a check refuses, report its `FAIL` lines and stop.
