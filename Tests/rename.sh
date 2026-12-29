#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

tmp=$(mktemp -d "${TMPDIR:-/tmp}/App rename.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
project="$tmp/Example source"
mkdir -p "$project/docs" "$project/Tests"
cp -R scripts Info.plist README.md CHANGELOG.md run.sh build.sh Package.swift Resources \
    Sources "$project"
cp -R Tests/ClockwiseTests "$project/Tests"
cp docs/database.md "$project/docs/"
cd "$project"
tool=./scripts/app-name.swift
original=$("$tool" name)
sample="Example Timer"
if [ "$original" = "$sample" ]; then sample="Second Timer"; fi
printf '\nUnrelated changes stay here. Time and App are ordinary words.\n' >>README.md
cp -R "$project" "$tmp/before"

must_fail() {
    if "$@" >"$tmp/error" 2>&1; then
        printf 'Unexpected success for %s\n' "$*" >&2
        exit 1
    fi
}

"$tool" check "$original"
"$tool" preview "$sample" >"$tmp/preview"
grep -Fq "$sample.app" "$tmp/preview"
grep -Fq 'Sources/Clockwise, Tests/ClockwiseTests' "$tmp/preview"
grep -Fq 'com.github.verrchu.clockwise' "$tmp/preview"
for name in '' ' ' ' Another' 'Another ' 'A  B' '../Other' 'A:B' 'A.app' '-option' 'A&B'; do
    must_fail "$tool" apply "$name"
done
diff -r "$tmp/before" "$project"

# Missing and ambiguous anchors, conflicting metadata and links fail before any writes.
echo "# $original history" >> CHANGELOG.md
must_fail "$tool" apply "$sample"
cmp Info.plist "$tmp/before/Info.plist"
cmp README.md "$tmp/before/README.md"
cp "$tmp/before/CHANGELOG.md" .
echo "# $sample history" >> CHANGELOG.md
must_fail "$tool" apply "$sample"
cp "$tmp/before/CHANGELOG.md" .
echo broken > docs/database.md
must_fail "$tool" apply "$sample"
cmp Info.plist "$tmp/before/Info.plist"
mv docs/database.md "$tmp/broken"
ln -s "$tmp/before/docs/database.md" docs/database.md
must_fail "$tool" apply "$sample"
test -L docs/database.md
mv docs/database.md "$tmp/link"
cp "$tmp/before/docs/database.md" docs/
for key in CFBundleName CFBundleIdentifier CFBundleExecutable CFBundleIconFile CFBundlePackageType; do
    plutil -replace "$key" -string "Invalid-$original" Info.plist
    must_fail "$tool" check
    cp "$tmp/before/Info.plist" .
done
for path in Package.swift Resources/Clockwise.icns Sources/Clockwise/ClockwiseApp.swift \
    Sources/Clockwise/SessionStore.swift Tests/ClockwiseTests/AppWindowTests.swift; do
    mv "$path" "$tmp/missing"
    must_fail "$tool" apply "$sample"
    cmp Info.plist "$tmp/before/Info.plist"
    mv "$tmp/missing" "$path"
done
chmod u-w docs/database.md
must_fail "$tool" apply "$sample"
chmod u+w docs/database.md
diff -r "$tmp/before" "$project"

for name in "$sample" Time App "$original"; do
    "$tool" apply "$name"
    "$tool" check "$name"
    "$tool" apply "$name" | grep -q 'No changes'
    test "$(plutil -extract CFBundleName raw Info.plist)" = "$name"
    test "$(plutil -extract CFBundleDisplayName raw Info.plist)" = "$name"
    grep -Fq "# $name for macOS" README.md
    grep -Fq "dist/$name.app" README.md
    grep -Fq "Unrelated changes stay here. Time and App are ordinary words." README.md
    grep -Fq '../Sources/Clockwise/' docs/database.md
    tail -n +2 CHANGELOG.md > "$tmp/history"
    tail -n +2 "$tmp/before/CHANGELOG.md" | cmp "$tmp/history" -
done
diff -r "$tmp/before" "$project"

# Refuse to build into another app's folder. Stub both commands for a launch-path check.
"$tool" apply "Example Timer"
must_fail "$tool" check "Different"
mkdir -p "dist/Example Timer.app"
touch "dist/Example Timer.app/untouched"
must_fail ./build.sh
test -f "dist/Example Timer.app/untouched"
grep -q 'Refusing to overwrite' "$tmp/error"
printf '#!/bin/sh\nexit 0\n' >build.sh
mkdir "$tmp/bin"
printf '#!/bin/sh\ntest "$#" -eq 2 && test "$1" = -g && test "$2" = "dist/Example Timer.app"\n' \
    >"$tmp/bin/open"
chmod +x "$tmp/bin/open"
PATH="$tmp/bin:$PATH" ./run.sh
printf 'Rename checks passed.\n'
