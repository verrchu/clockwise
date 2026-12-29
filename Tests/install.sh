#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

tmp=$(mktemp -d "${TMPDIR:-/tmp}/Clockwise test.XXXXXXXX")
test_home="$tmp/Test Home"
project="$tmp/Clockwise source"
apps="$test_home/Applications"
name=$(./scripts/app-name.swift name)
app="$apps/$name.app"
build="$project/dist/$name.app"
icon=Resources/Clockwise.icns
pid=''

cleanup() {
    if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || true; fi
    chflags nouchg "$app" 2>/dev/null || true
    rm -rf "$tmp"
}
trap cleanup EXIT

expect_failure() {
    if "$project/install.sh" >"$tmp/log" 2>&1; then
        printf 'Unexpected success during %s\n' "$1" >&2
        exit 1
    fi
    test -z "$(find "$apps" -name '.Clockwise.*' -print)"
}

mkdir "$test_home" "$project" "$project/docs"
cp docs/database.md "$project/docs/"
cp -R scripts README.md CHANGELOG.md "$project"
cp -R Package.swift Package.resolved Info.plist Resources Sources Tests build.sh install.sh "$project"
# Reuse SwiftPM’s normal download cache, then isolate every installer invocation.
swift package --package-path "$project" --force-resolved-versions resolve
export HOME="$test_home"
export CFFIXED_USER_HOME="$test_home"
cd "$tmp"
"$project/install.sh"
codesign --verify --strict "$app"
diff -r "$build" "$app"
cmp "$project/Info.plist" "$app/Contents/Info.plist"
test "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = com.github.verrchu.clockwise
test "$(plutil -extract CFBundleExecutable raw "$app/Contents/Info.plist")" = Clockwise
test -x "$app/Contents/MacOS/Clockwise"
test "$(plutil -extract CFBundleIconFile raw "$app/Contents/Info.plist")" = Clockwise.icns
if plutil -extract LSUIElement raw "$app/Contents/Info.plist" >/dev/null 2>&1; then
    printf 'The app should use the default Dock policy.\n' >&2
    exit 1
fi
cmp "$project/$icon" "$app/Contents/$icon"
notice=Resources/GRDB-LICENSE.txt
cmp "$project/$notice" "$app/Contents/$notice"
privacy="$app/Contents/Resources/GRDB_GRDB.bundle/Contents/Resources/PrivacyInfo.xcprivacy"
plutil -lint "$privacy"
iconutil --convert iconset --output "$tmp/Clockwise.iconset" "$app/Contents/$icon"
for size in 16 32 128 256 512; do
    test -s "$tmp/Clockwise.iconset/icon_${size}x${size}.png"
    test -s "$tmp/Clockwise.iconset/icon_${size}x${size}@2x.png"
done

# Another identity or executable can share the same display name. Protect both paths.
for key in CFBundleIdentifier CFBundleExecutable; do
    plutil -replace "$key" -string example.previous "$app/Contents/Info.plist"
    expect_failure "older installed $key"
    grep -q 'Refusing to overwrite' "$tmp/log"
    test "$(plutil -extract "$key" raw "$app/Contents/Info.plist")" = example.previous
    cp "$project/Info.plist" "$app/Contents/Info.plist"
    plutil -replace "$key" -string example.previous "$build/Contents/Info.plist"
    expect_failure "older build $key"
    grep -q 'Refusing to overwrite' "$tmp/log"
    test "$(plutil -extract "$key" raw "$build/Contents/Info.plist")" = example.previous
    cp "$project/Info.plist" "$build/Contents/Info.plist"
done

# Preserve nested links to files outside the app.
touch "$tmp/other"
ln "$tmp/other" "$app/linked"
expect_failure 'linked file in installed copy'
test "$app/linked" -ef "$tmp/other"
unlink "$app/linked"
ln -s "$tmp/other" "$build/linked"
expect_failure 'linked file in build'
test -L "$build/linked"
unlink "$build/linked"

# Never replace a mapped development binary either. Run a temporary stand-in only.
binary="$build/Contents/MacOS/Clockwise"
mv "$binary" "$tmp/original"
printf '%s\n' '#include <unistd.h>' 'int main() { sleep(60); }' | clang -x c - -o "$binary"
"$binary" &
pid=$!
expect_failure 'running build'
grep -q 'is running' "$tmp/log"
kill -0 "$pid"
kill "$pid"
wait "$pid" 2>/dev/null || true
pid=''
mv "$tmp/original" "$binary"

# An icon-only difference must invalidate an otherwise up-to-date signed build.
printf 'old icon' >"$build/Contents/$icon"
codesign --force --sign - "$build"
codesign --verify --strict "$build"
touch -t 200001010000 "$build" "$tmp/before"
"$project/build.sh"
test "$build" -nt "$tmp/before"
cmp "$project/$icon" "$build/Contents/$icon"
codesign --verify --strict "$build"

# A missing dependency notice must be restored even when the binary has not changed.
mv "$build/Contents/$notice" "$tmp/missing-license.txt"
codesign --force --sign - "$build"
"$project/build.sh"
cmp "$project/$notice" "$build/Contents/$notice"
codesign --verify --strict "$build"

# Exercise the same installer after a source rename, without replacing an earlier copy.
new_name="Example Timer"
if [ "$name" = "$new_name" ]; then new_name="Second Timer"; fi
new_app="$apps/$new_name.app"
"$project/scripts/app-name.swift" apply "$new_name"
expect_failure 'older name still installed'
grep -q 'Found another copy' "$tmp/log"
test ! -e "$new_app"
diff -r "$build" "$app"
mv "$app" "$tmp/Previous.app"
"$project/install.sh"
codesign --verify --strict "$new_app"
test "$(plutil -extract CFBundleDisplayName raw "$new_app/Contents/Info.plist")" = "$new_name"
test "$(plutil -extract CFBundleName raw "$new_app/Contents/Info.plist")" = "$new_name"
diff -r "$project/dist/$new_name.app" "$new_app"
mv "$new_app" "$tmp/New.app"
mv "$tmp/Previous.app" "$app"
"$project/scripts/app-name.swift" apply "$name"

# Keep the real signed build and inject failures only in this temporary checkout.
touch "$app/obsolete"
mv "$app/Contents/$icon" "$tmp/previous.icns"
printf '#!/bin/sh\nexit 1\n' >"$project/build.sh"
expect_failure 'failed build'
test -f "$app/obsolete"
printf '#!/bin/sh\nexit 0\n' >"$project/build.sh"
printf 'tampered' >>"$build/Contents/$notice"
expect_failure 'invalid signature'
test -f "$app/obsolete"
cp "$project/$notice" "$build/Contents/$notice"

ditto "$build" "$tmp/Other build.app"
plutil -replace CFBundleIdentifier -string example.other "$build/Contents/Info.plist"
codesign --force --sign - "$build"
codesign --verify --strict "$build"
expect_failure 'wrong build identity'
test -f "$app/obsolete"
mv "$build" "$tmp/Rejected.app"
mv "$tmp/Other build.app" "$build"

chflags uchg "$app"
expect_failure 'locked destination'
chflags nouchg "$app"
test -f "$app/obsolete"
"$project/install.sh"
test ! -e "$app/obsolete"
diff -r "$build" "$app"
codesign --verify --strict "$app"

# Run a harmless stand-in, never the timer.
binary="$app/Contents/MacOS/Clockwise"
printf '%s\n' '#include <unistd.h>' 'int main() { sleep(60); }' | clang -x c - -o "$binary"
"$binary" &
pid=$!
expect_failure 'running copy'
grep -q 'is running' "$tmp/log"
kill -0 "$pid"
mv "$app" "$tmp/Other.app"
ditto "$build" "$app"
"$project/install.sh"
kill "$pid"
wait "$pid" 2>/dev/null || true
pid=''

plutil -replace CFBundleIdentifier -string example.other "$app/Contents/Info.plist"
expect_failure 'unrelated app'
test "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" = example.other
mv "$app" "$tmp/Unrelated.app"
touch "$app"
expect_failure 'conflicting file'
test -f "$app"
mv "$app" "$tmp/ordinary-file"
ln -s "$build" "$app"
expect_failure 'linked destination'
test -L "$app"
mv "$apps" "$tmp/Old Applications"
mkdir "$tmp/Elsewhere"
ln -s "$tmp/Elsewhere" "$apps"
expect_failure 'linked Applications folder'
test -L "$apps"
test ! -e "$tmp/Elsewhere/$name.app"

printf 'Installer checks passed.\n'
