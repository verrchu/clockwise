# App rename checklist

Use this checklist for every rename. The two name fields in
[Info.plist](../Info.plist) must agree. The Finder and Dock names, app menu, window titles,
alerts, accessibility labels and `.app` paths use that value. A rename edits the checkout
only. It never quits a process, replaces an installed app or changes a database.

## Decide the scope

- [ ] Record which names change in the issue. The display name, Swift project, macOS
      identity and external services are independent. Changing a title in the Dock does
      not move the database or rename the Swift target.
- [ ] For a full rename, record the old product and identifier separately. The preview
      lists both, even when the display name already matches.
- [ ] Preserve the bundle identifier and stored data by default. If the owner requests a
      new macOS identity, agree on a migration or a fresh start first. Never remove an
      earlier app, database or preferences automatically.

## Prepare and apply

- [ ] Confirm the approved spelling and capitalization. Start with a clean
      issue branch. Check likely Mac app and cask collisions before any public release.
- [ ] Choose a name made of letters and digits, with single spaces or hyphens between
      words. Omit the `.app` suffix. Preview the changes first. For example, from the
      project root run

```sh
tool=./scripts/app-name.swift
old=$("$tool" name)
new='Example Timer'
"$tool" check "$old"
"$tool" preview "$new"
```

- [ ] Check the preview and then run

```sh
"$tool" apply "$new"
"$tool" check "$new"
git diff
```

- [ ] Check the current README, [database guide](database.md) and history title. Keep past
      entries, research findings and images intact. Review current advice and links by hand.
      The tool matches specific fields. If a match is missing or ambiguous, reconcile the
      wording and update the [script](../scripts/app-name.swift) and tests before retrying.
      A second apply with the same name should leave the files unchanged.

## Review the project identity

- [ ] The tool only applies the display name. For a full project rename, update
      `Package.swift`, the target and test directories, module imports, app delegate,
      snapshots directory, queue label, icon file and executable together. Keep the
      reference images byte-for-byte identical for an internal rename.
- [ ] Update the identity checks in the tool, shell fixtures, build and installer,
      snapshot recording variable, formatter hook, manual workflow status label and
      documented test commands. Keep display names with spaces working.
- [ ] For a new macOS identity, update `CFBundleIdentifier` and the matching Application
      Support directory in the store and docs. Check the preferences domain, frame autosave
      key, startup errors and signing identity. Recheck the [database guide](database.md).
- [ ] Search tracked paths and content for each old spelling, including the executable
      and identifier if different. Check the staged version after moving files. Classify
      remaining references such as dated screenshots or source links in the PR.

```sh
git ls-files | grep -iF -e "$old"
git grep -inIF -e "$old" --
git diff --cached --summary
```

## Verify and document

- [ ] Run the following checks, including [snapshot tests](../GUIDELINES.md#visual-regression-tests).
      The rename and installer tests use temporary projects and never open the app.

```sh
./Tests/rename.sh
./Tests/install.sh
./Tests/swift-format.sh
./.githooks/pre-commit --all
swift test --force-resolved-versions
./build.sh
cmp Info.plist "dist/$new.app/Contents/Info.plist"
codesign --verify --strict "dist/$new.app"
"$tool" check "$new"
```

- [ ] In an isolated test home with sample data, inspect Finder, Dock, About, Settings,
      menu bar and widget actions, accessibility names and calendar title. Quit before
      switching builds. Check that tasks, history, preferences and window position survive
      a display rename. For an approved fresh start, check defaults on first launch, data
      retention on the second and that the previous files are untouched.
      Add a [history entry](../GUIDELINES.md#app-history) for the actual rename.
- [ ] Test release scripts offline. Check badges, asset names, signing and [Homebrew][brew].
      A product rename leaves the repository URL, external listings and release files alone.
      Get explicit approval for external changes.

## Recovery

If a rename is interrupted, review `git diff` and restore only the tool’s changes from
your clean starting point. For a completed display rename, preview and apply `"$old"` to
reverse those fields. Review project and identifier changes separately before continuing.

For a real update, follow the [installation instructions](../README.md#run-the-timer).
Quit any running copy before moving an earlier app aside. Check the bundle identity first,
leave unrelated apps alone and keep the previous copy until the new one is verified. Avoid
opening two builds against the same data. A display name alone needs no data migration.

[brew]: https://github.com/verrchu/clockwise/issues/171
