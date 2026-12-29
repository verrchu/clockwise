# Package an Apple silicon release

Run `./package-release.sh` on an Apple silicon Mac with the project's
[development tools](../README.md#development). It prepares local files only. It never launches
or installs the app, creates tags, uploads files or touches task data.

The app has an ad hoc signature. Gatekeeper can block the downloaded app on first launch because
it lacks [Developer ID signing and notarization](https://github.com/verrchu/clockwise/issues/175).
See [Apple's guidance on safely opening Mac apps](https://support.apple.com/en-us/102445).

## Prepare the commit

1. Choose a new version. In [Info.plist](../Info.plist), set `CFBundleShortVersionString` to
   `X.Y.Z` and increment the positive integer `CFBundleVersion` for every build. For example,
   version `0.1.0` build `1` could become `0.1.1` build `2`. Keep both fields as strings.
   The eventual tag is `v0.1.1` in this example. Never reuse a published version.
2. Commit and review the change. If the product name changes, follow the
   [rename checklist](renaming.md). Complete the [local checks](../GUIDELINES.md#manual-pr-checks)
   and [privacy review](../GUIDELINES.md#treat-all-project-activity-as-public).
3. Check out the reviewed commit with no tracked changes. From the project root run

```sh
git log -1 --oneline
./package-release.sh
```

The script exports the committed build inputs to a fresh directory, resolves the pinned
dependencies and builds in release mode. It strips debug information, adds the project license
and signs the finished app. It checks the extracted ZIP for the expected files, embedded SQL,
icon, GRDB resources, privacy manifest, licenses, signature and local build paths. It also checks
the arm64 executable's deployment target and linked libraries. GRDB is compiled into the app
and uses macOS SQLite. Homebrew needs no separate SQLite formula.

## Check the download and hand it off

For version `0.1.1`, inspect `dist/releases/v0.1.1/`. The directory contains exactly three files.

| File | Purpose |
| --- | --- |
| `<Name>-0.1.1-arm64.zip` | One `<Name>.app`. Only the ZIP filename replaces spaces with hyphens. |
| `<Name>-0.1.1-arm64.zip.sha256` | SHA-256 of the finished download and its filename |
| `commit.txt` | Full source commit ID for verifying the upload |

Verify the files from the repository root before handing them to the
[draft upload step](https://github.com/verrchu/clockwise/issues/185).

```sh
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
release="dist/releases/v$version"
git rev-parse HEAD | cmp - "$release/commit.txt"
(cd "$release" && shasum -a 256 -c *.zip.sha256 && unzip -l *.zip)
```

Keep the original ZIP and checksum together. Use those exact bytes for any later upload and
the same checksum for the [Homebrew cask](https://github.com/verrchu/clockwise/issues/174).
Publishing requires a separate decision.

If packaging fails, correct the reported problem and retry. The script refuses to replace any
existing version directory, even an empty one. Inspect it first. To retry an unpublished build,
move that directory to a separate backup location and rerun from the reviewed commit. Preserve
any released files and choose a new version for subsequent changes.

Run `./Tests/package-release.sh` to test a renamed app, invalid inputs and repeat attempts in a
temporary project.
