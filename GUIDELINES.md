# Development guidelines

## Product scope

Check proposals, dependencies and pull requests against the
[product commitments](README.md#product-commitments).

- Keep the app free and open source. Never add paid plans, subscriptions, purchases or
  features behind a paywall.
- Keep all user data on the user’s Mac. The app must work offline. Exclude accounts and
  sign-in, even as optional features. Do not add telemetry, cloud sync or server-side tracking.
- Target the macOS desktop on Apple M-series Macs only. Skip Intel builds, ports to other
  platforms and compatibility work for older macOS versions, including backports and fallback
  interfaces. The [build minimum](README.md#run-the-timer) can change as the app evolves.

## Choosing dependencies

Before writing custom code for a common task, consider macOS APIs, packages the app already
uses and mature third-party libraries. For example, the app uses GRDB for SQLite database
access. For logging, consider Apple’s `Logger` API.

Prefer an established option when it meets the app’s needs and reduces ongoing maintenance.
Weigh its track record, licensing, privacy risks and integration costs. Keep user data local
and the app fully functional offline. Use a small custom implementation when it’s a better fit.

## Treat all project activity as public

Even in a private repository, treat everything people, agents, bots and workflows write, name,
generate, upload or expose in Git, on GitHub or in connected project tools as public. This covers
all files, history and current or future features. The examples below are not exhaustive.

Leave out credentials and other secrets, private links such as signed URLs, personal or customer
data and unrelated context such as private chats. Omit local account paths and machine or display
identifiers such as hostnames and serial numbers. Use project-relative paths, placeholders,
synthetic data and minimal sanitized log excerpts.

- **Before posting or editing**, check titles, headings, descriptions, links, comments and reviews
  on every issue and pull request. Do the same for repository About text, URLs, topics, labels,
  milestones, projects, Discussions, wikis, Pages and releases.
- **Before a commit or upload**, inspect filenames, contents and embedded metadata. Include code,
  tests, data, docs, configuration, [screenshots](#app-history), recordings, logs, attachments
  and packages.
- **Before automation runs**, check what workflows and integrations will expose in CI logs,
  artifacts, caches and other output. Read credentials from a secret store. Keep their values
  out of configuration and output.
- **Before each commit**, review the staged diff (`git diff --cached`), message and trailers.
  Check both local author and committer fields. Use a public name and a GitHub no-reply or
  deliberately public email address.
- **Before pushing**, check branch and tag names, tag messages and tagger identities. Inspect
  **every outgoing commit**, even if a later commit removed the data. For an issue branch, use
  `git log --no-use-mailmap --format=fuller -p -m origin/main..HEAD`.
- **During [independent review](#from-request-to-merge)**, recheck the PR and every commit.
- **Before merging**, check the squash or merge commit message, trailers and identities. GitHub
  selects the author email separately from local Git. Pass an approved address with
  `gh pr merge --author-email`.

If you suspect a leak, stop sharing the material and tell the owner privately where to look without
repeating the data. These checks do not authorize publication, history rewrites or force-pushes.

## Track all project changes in Git

Commit every project change, including requirements, guidelines, research, code, tests and
configuration. Use an issue branch and a pull request (PR) for each change.

Store research results in the repository’s top-level `research/` directory.

## From request to merge

The project owner sets priorities and makes product decisions. Agents handle the work in GitHub.
Keep the [issue status](#issue-status) current at each handoff.

1. **Coordinate.** Turn each specification, feature request or bug report into one or more GitHub
   issues. Choose an [issue scope](#issue-scopes) and describe the outcome, acceptance criteria
   and how to verify them. Bring unresolved product questions to the owner. Reserve a
   [worktree](#worktree-pool) and spawn an implementing agent with the issue, branch and slot path.
2. **Implement.** Work in the assigned slot, check the change against the issue and
   [update the documentation](#keep-documentation-current). Push the branch and open a PR
   targeting `main` with a summary, verification results and a closing reference such as
   `Closes #42`. Follow the [local checks policy](#manual-pr-checks). Post the full head commit
   SHA and local results on the PR. Send the coordinator the PR link and SHA.
3. **Review independently.** The coordinator spawns a separate reviewing agent with the issue, PR
   and exact head SHA. The reviewer reads the issue and diff, checks the local results and
   independently verifies the changes at that SHA. They check the acceptance criteria and
   [documentation](#keep-documentation-current), then post findings on the PR. The reviewer
   may inspect the same slot read-only while the implementer pauses edits. Confirm that its
   HEAD matches the revision under review.
4. **Resolve feedback.** The implementer replies on the PR, fixes findings, pushes updates and
   repeats the handoff. The reviewer checks each update until both agents agree on the
   same revision. Record the reviewer's decision and the implementer's agreement on the PR
   with the final SHA. Any later push needs another review.
5. **Merge.** Once feedback is resolved, the implementer confirms that the current PR head is
   the reviewed revision and merges it. Use `gh pr merge` with `--match-head-commit` set to the
   reviewed SHA and supply a compliant `--subject` and `--body` for a squash or merge commit.
   Verify the merge and issue closure, then return the slot to the coordinator.

When both agents use one GitHub account, identify each role in PR comments. If GitHub prevents
formal self-approval, the independent reviewer records the decision in a comment on the reviewed
SHA. Respect branch protection and any required approvals.

## Manual PR checks

**Hosted checks are paused for every PR.** Do not dispatch or rerun **Clockwise PR checks**
until the owner resumes hosted checks. Waiting for a suitable GitHub macOS runner can take
longer than testing locally. [Issue #184](https://github.com/verrchu/clockwise/issues/184)
tracks alternative runners.

Keep the [workflow](.github/workflows/pr-checks.yml) manual and maintained. When the build,
toolchain or tests change, review its runner, commands and snapshot handling for compatibility.
Leave automatic triggers off.

For code, tests, dependencies, packaging or build changes, run the formatting check and full
Swift suite locally with Xcode, including database and [snapshot tests](#visual-regression-tests).
For documentation-only changes, check the affected content and links. Report the results and
any limitations on the PR. Recheck changes after each push. Every PR still needs independent
review and agreement on its exact head SHA.

```sh
./.githooks/pre-commit --all
swift test --force-resolved-versions
```

<details>
<summary>Hosted procedure for use only after the owner resumes checks</summary>

The hosted result is advisory. GitHub allows a merge without a successful run.

Use the full PR diff against `main` to decide whether to start the workflow.

- **Skip the workflow** for changes limited to documentation, research notes or other
  content with no effect on the app, build or checks. This includes README screenshots.
- **Run the workflow** for changes to code, tests, dependencies or anything that can affect
  the app, build, formatting or CI. This includes snapshot references used by tests.

The implementer runs these commands in the assigned worktree. Check that the open PR targets
`main`, `isCrossRepository` is false and the branch and SHA match the local checkout.
Run only trusted branches. [Check what the run exposes](#treat-all-project-activity-as-public)
and keep secrets out of it. Never run untrusted fork code with write access.

```sh
branch=$(git branch --show-current)
sha=$(git rev-parse HEAD)
echo "$branch $sha"
gh pr view "$branch" --json state,baseRefName,isCrossRepository,headRefName,headRefOid
```

Once confirmed, dispatch on the PR branch. Find the run ID in the returned URL or list the
manual runs for that commit.

```sh
gh workflow run pr-checks.yml --ref "$branch"
gh run list --workflow pr-checks.yml --event workflow_dispatch --branch "$branch" --commit "$sha"
```

Share the run URL with the coordinator and on the PR. Review can start while checks run.
Replace the example ID with the run ID and watch to completion. Post the result on the PR.
The implementer and reviewer each verify it with the last three commands from the PR branch.

```sh
run=12345678
gh run watch "$run" --exit-status
gh run view "$run" --json workflowName,event,headSha,conclusion,url
gh pr checks --json name,state,link
gh pr view --json headRefOid
```

Check that **PR checks** ran via `workflow_dispatch` and that `headSha` matches both
`headRefOid` and the SHA under review. The **Clockwise PR checks** commit status links to
that run. A passing run shows `success` in Actions and `SUCCESS` on the PR.

Inspect failures with `gh run view "$run" --log-failed`. Share the cause and any remaining
risk with the reviewer. On snapshot failures, the `visual-diffs-<attempt>` artifact contains
the synthetic reference, failure and difference PNGs for one day.

After a push, amend or rebase that changes the SHA, reassess the full diff and review the new
revision. If checks apply, start a fresh run even when the latest commit only edits documentation.
Earlier results stay with the old commit. A comment alone needs no rerun.

</details>

## Desktop testing

Use command-line checks such as `swift test`, `./build.sh` and `gh` for routine work. Send the
coordinator any checks that need the desktop. The coordinator batches them in one Computer Use
session where practical, using the app build for the revision under test. Avoid opening
new helper apps for each check. Protect the owner’s live timer and share results and screenshots
with the reviewer. Repeat specific checks when needed. See [Computer Use approvals][approvals].

[approvals]: research/computer-use-approvals.md

## Visual regression tests

Run `swift test` with full Xcode. If the Command Line Tools are selected, set
`DEVELOPER_DIR` in the current shell to use Xcode for these checks.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
mkdir -p .build/visual-diffs
swift test --filter VisualSnapshotTests --attachments-path .build/visual-diffs
```

The [tests](Tests/ClockwiseTests/VisualSnapshotTests.swift) render production views offscreen
using sample data, fixed readings, dark appearance and a 1× scale. Check the
[reference images](Tests/ClockwiseTests/__Snapshots__/VisualSnapshotTests) for the running
timer with a long title, a half-finished break, the task menu and overlapping calendar sessions.

The widget and menu render on black so the same references work with Reduce Transparency on
or off. The calendar renders on dark gray. All four comparisons require an exact pixel match.
The [widget](Tests/ClockwiseTests/TimerViewTests.swift) and
[menu](Tests/ClockwiseTests/TimerMenuTests.swift) tests check how accessibility settings
affect opacity. Keep checking live windows for glass over a desktop, animations, focus and
interactions.

A missing reference fails the test. On a mismatch, compare the reference, failure and
difference PNGs in `.build/visual-diffs`. These references were recorded on macOS 27.3.1 with
Xcode 27.3. Fonts and symbols can change with the OS, so check versions before accepting a diff.

If a Retina display produces images twice the reference dimensions, check the same build at
1× before changing references. With Xcode 27.3 selected as above, this runs the full Swift
Testing bundle at 1× for this process only. It leaves system display settings unchanged.

```sh
(
  export DYLD_FRAMEWORK_PATH="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/Library/Frameworks"
  export DYLD_LIBRARY_PATH="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/usr/lib"
  runner="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/libexec/swift/pm"
  binary="$PWD/.build/debug/ClockwiseTests.xctest/Contents/MacOS/ClockwiseTests"
  "$runner/swiftpm-testing-helper" --test-bundle-path "$binary" -AppleMagnifiedMode YES \
    "$binary" --testing-library swift-testing
)
```

After an intentional change, record only the affected sample. Use the first argument of
`snapshot` as its name. For example, to update the break image, run

```sh
CLOCKWISE_RECORD_SNAPSHOT=widget-break swift test --filter VisualSnapshotTests.widgetBreak
swift test --filter VisualSnapshotTests
```

The recording run fails by design. Inspect the new image and its metadata under the
[privacy checks](#treat-all-project-activity-as-public), then confirm the next run passes.
Review the changed PNG alongside the code in the same PR.

## Keep documentation current

For every change, check the [README](README.md), [app history](CHANGELOG.md) and other affected
guidance. Update the relevant passages in the same PR. Keep setup instructions, examples and
controls accurate. Remove obsolete milestones, outdated instructions and resolved questions
from current guidance. Preserve dated snapshots and research findings. If earlier advice could
be mistaken for current instructions, date it and link to the current guidance.

Reviewers check instructions, examples and links against the reviewed revision, including
relevant text outside the diff. Verify that the [app history](#app-history) covers every
user-facing change and that the navigation marks the latest snapshot as current.

## Renaming the app

For every app name change, follow the [rename checklist](docs/renaming.md). Use
[`scripts/app-name.swift`](scripts/app-name.swift) to preview, apply and verify the rename.
Run `./Tests/rename.sh` and `./Tests/install.sh` alongside the Swift suite. Keep new name
references in sync with the script and tests when changing documentation or packaging.
Record the scope explicitly. A display name, project name and macOS identity can change
independently. Review the tool’s list of source paths and identities and search the full
checkout for leftovers. Preserve data by default. A new storage domain needs an explicit
migration or fresh-start decision. Leave earlier data and dated app history intact. Track
external changes such as a repository or Homebrew cask rename separately.

## App history

For each user-facing change, update the [app history](CHANGELOG.md) in the same PR. Add a dated
snapshot, newest first, and update the navigation. Describe how the app looks and what it can do
without relying on earlier entries. Explain what changed and link to the previous snapshot, the
issue or PR and the exact app revision. You can commit the app changes first and use that commit’s
SHA in a second commit on the same branch. Internal-only work needs no entry.

When a screenshot helps explain the change, capture the app with sample data on a clean background.
Export with a generic color profile such as sRGB or Display P3. Check the image and its metadata,
including EXIF and the embedded ICC profile, for private details and device identifiers.

Commit the image under `docs/changelog/` with a unique, descriptive name such as
`issue-42-overlay.png`. Preserve earlier entries and images. Embed the new image with a relative
path and useful alt text.

Reviewers check the snapshot and transition against the app, follow the links and verify that
the images render clearly. Check the images and metadata, including color profiles, for private
information.

## Issue status

For work that goes through a PR, use the native GitHub issue **Status** field. GitHub may update
it automatically when a PR opens or merges. Check first, correct any stale status and verify the
result. A repeated handoff alone should never move an issue backwards.

- Leave queued issues in **Backlog**. On pickup, the implementer sets **In progress** before
  starting work. The coordinator verifies the status at handoff.
- When the PR is ready for independent review, the implementer confirms **In review**. Return to
  **In progress** only when resuming work, including fixes. Restore **In review** when handing
  the changes back to the reviewer.
- After merge, the implementer verifies that the issue is closed and **Done**. Never close the
  issue or mark it **Done** before merge.

For example, replace `15` with the issue number and check the state and status.

```sh
number=15
gh api "repos/{owner}/{repo}/issues/$number" --jq '[.state, .status.name] | @tsv'
```

If the open issue needs to move to **In progress**, look up the IDs and set the status. For a
different stage, replace `In progress` with its exact name.

```sh
issue_id=$(gh issue view "$number" --json id --jq .id)
status_id=$(gh api graphql -F owner='{owner}' -F repo='{repo}' -f query='
  query($owner: String!, $repo: String!) {
    repository(owner: $owner, name: $repo) { planningStatuses(first: 50) { nodes { id name } } }
  }' --jq '.data.repository.planningStatuses.nodes[] | select(.name == "In progress").id')
gh api graphql -F issue="$issue_id" -F stage="$status_id" -f query='
  mutation($issue: ID!, $stage: ID!) {
    updateIssue(input: {id: $issue, statusId: $stage}) { issue { number status { name } } }
  }'
```

## Operator actions

For each action that requires the owner, such as installing a missing package, open a separate
GitHub issue or reuse an open one for the same action. Assign it to `@verrchu`. Use the usual
[scoped title](#issue-scopes) and matching scope label, plus `needs-operator`. The owner handles
the action directly, without an implementing agent or extra worktree.

Describe the exact action, why help is needed, what depends on it and how to verify completion.
Omit credentials and secrets. On each affected issue, use **Relationships → Mark as blocked by**
to select the operator issue. Share its link with the owner and continue independent work. When
the owner reports completion, verify the prerequisite before resuming blocked work.

## Issue scopes

This table is the complete list of scopes for issues and commits. Choose the primary area of the
change. Split independent changes into separate issues.

| Scope | GitHub label | Use for |
| --- | --- | --- |
| `[docs]` | `scope:docs` | Requirements and written guidance |
| `[research]` | `scope:research` | Investigations and feasibility studies |
| `[tracking]` | `scope:tracking` | Timer behavior and time records |
| `[overlay]` | `scope:overlay` | Floating UI, Spaces and displays |
| `[app]` | `scope:app` | Other macOS app behavior and integration |
| `[tooling]` | `scope:tooling` | Development tools, builds and CI |

Start each issue title with its bracketed scope and apply exactly one matching scope label. For
example, `[overlay] Keep the timer visible when switching Spaces` takes `scope:overlay`. Additional
labels such as `bug` may describe the kind of work. To change the allowed scopes, update this table
and the GitHub labels together through a reviewed change.

## Worktree pool

Keep the primary checkout on `main` for coordination. Only the coordinator assigns the eight
reusable worktrees under `.worktrees/`. Limit parallel work to **eight active issues**. Each
issue keeps one slot through review and merge. Queue additional issues on GitHub until a
slot is free.

The project sets no separate limit on the number of agents. The implementer and independent
reviewer share the issue’s worktree. The reviewer checks the exact PR revision read-only while
the implementer pauses edits. Runtime limits may affect how many agents can run at once.

Run this from the primary checkout to create the pool or expand it. The loop skips existing
paths, so a clone with slots 1–4 gains only slots 5–8.

```sh
git fetch origin main &&
for n in 1 2 3 4 5 6 7 8; do
  slot=".worktrees/slot-$n"
  if [ -e "$slot" ] || [ -L "$slot" ]; then
    continue
  fi
  git worktree add --detach "$slot" origin/main || break
done
```

Verify that Git lists the primary checkout and all eight slots. Before assigning an issue,
inspect the candidate slot. For example, check slot 1.

```sh
git worktree list
git -C .worktrees/slot-1 status --short --branch
```

Use only an unassigned, clean slot with a detached HEAD. Leave active branches, unexpected commits
and unsaved work alone. Start a fresh branch from `origin/main` for the issue, then give the
implementer the slot path. For example, issue 42 could use the following branch.

```sh
git fetch origin main &&
  git -C .worktrees/slot-1 switch --no-track -c issue-42-overlay origin/main
```

After merge, confirm both agents have finished, the slot is clean and its HEAD matches the merged
PR's final head SHA. Detach it at the updated main so the next issue can reuse the same directory.

```sh
git fetch origin main &&
  git -C .worktrees/slot-1 switch --detach origin/main
git -C .worktrees/slot-1 status --short --branch
```

## Commit messages

Start every new commit headline with the [issue's scope](#issue-scopes) in brackets, then
summarize the change. Leave a blank line and explain what changed and why. Keep the scope prefix
in the headline only. Follow this format for fixes, squash commits and merge commits too.

```text
[docs] Clarify how the overlay follows the active desktop

Describe a round trip between two Spaces so testers can verify that the same tracking session
remains visible and keeps its elapsed time.
```

## Source readability

Wrap prose in Markdown, plain text, research notes and similar files at about 100 characters per
source line. Keep links and commands intact so they remain usable when reading the source directly.

## Swift formatting

Before staging Swift changes, run the bundled formatter on every Swift file you changed,
including `Package.swift`. Replace the example path below. Repeat after further edits and
include the formatting in the same commit as the change.

```sh
swift format format --in-place ./path/to/File.swift
git diff -- ./path/to/File.swift
```

Review the full diff. The formatter can rewrite `case let` patterns and move access modifiers.
Stage only the intended changes, check `git diff --cached` and test the result. Keep unrelated
cleanup in a separate reviewed PR.

[`.swift-format`](.swift-format) sets four-space indentation and a 100-column target. If output
differs between toolchains, compare `swift format --version`. Warnings from
`swift format lint -r Sources Tests` are advisory.

### Check the staged Swift files

After staging, run [`./.githooks/pre-commit`](.githooks/pre-commit) from the worktree root
unless you’ve enabled the automatic check below. It compares changed Swift files in the
index with the formatter’s output using the staged `.swift-format`. It leaves both the index and
working files alone. If a check fails, fix the reported problem, review the diff and stage the
changes again. For a partially staged file, use `git add -p` to select the intended hunks.

To run this check automatically, first inspect `git config --show-origin --get-all core.hooksPath`
and the hooks directory shown by `git rev-parse --git-path hooks`. If you already use hooks,
keep them and run the check manually. Otherwise, opt in once per clone. The relative path runs
code from each worktree’s checkout, so enable it only for branches you trust.

```sh
git config --local core.hooksPath .githooks
```

To remove this setting, run

```sh
git config --local --unset --fixed-value core.hooksPath .githooks
```

Reviewers run `./.githooks/pre-commit origin/main` in a clean worktree at the exact PR head
with an up-to-date `origin/main`. This checks the index against the branches’ common ancestor.
Run `./Tests/swift-format.sh` to test the hook in temporary repositories.
