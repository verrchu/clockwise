# App rename checklist

Use this checklist whenever the public app name changes. The two name fields in
[Info.plist](../Info.plist) must agree. The Finder and Dock names, app menu, window titles,
alerts, accessibility labels and `.app` paths use that value. A rename edits the checkout
only. It never quits a process, replaces an installed app or changes a database.

## Prepare and apply

- [ ] Record the approved spelling and capitalization in an issue. Start with a clean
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
      entries, research and images intact. Review any new references and screenshots by hand.
      The tool matches specific fields. If a match is missing or ambiguous, reconcile the
      wording and update the [script](../scripts/app-name.swift) and tests before retrying.
      A second apply with the same name should leave the files unchanged.
- [ ] Keep the bundle ID `com.github.verrchu.stopwatch`, Application Support folder, SQLite
      files, preferences and window autosave keys unchanged. Leave the Swift package, internal
      executable, icon resource, test paths and commit status context stable. Review matches
      from `git grep -nF -e "$old" -- README.md GUIDELINES.md docs Sources Tests`.

## Verify and document

- [ ] Run the following checks, including [snapshot tests](../GUIDELINES.md#visual-regression-tests).
      The rename and installer tests use temporary projects and never open the app.

```sh
./Tests/rename.sh
./Tests/install.sh
swift test --force-resolved-versions
./build.sh
cmp Info.plist "dist/$new.app/Contents/Info.plist"
codesign --verify --strict "dist/$new.app"
```

- [ ] In an isolated test home with sample data, inspect Finder, Dock, About, Settings,
      menu bar and widget actions, accessibility names and calendar title. Quit before
      switching builds. Check that tasks, history, preferences and window position survive.
      Add a [history entry](../GUIDELINES.md#app-history) for the actual rename.
- [ ] Check badges, release asset names, signing and [Homebrew packaging][brew] separately.
      A product rename leaves the repository URL, external listings and release files alone.
      Get explicit approval for external changes.

## Recovery

If a rename is interrupted, review `git diff` and restore only the tool’s changes from
your clean starting point. For a completed rename, preview and apply `"$old"` to reverse
it. Recheck the resulting diff before continuing.

For a real update, follow the [installation instructions](../README.md#run-the-timer).
Quit any running copy before moving an earlier app aside. Check the bundle identity first,
leave unrelated apps alone and keep the previous copy until the new one is verified. Avoid
opening two builds against the same data. A name change needs no data migration.

[brew]: https://github.com/verrchu/clockwise/issues/171
