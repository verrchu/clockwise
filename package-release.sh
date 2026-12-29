#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
umask 022
export GIT_NO_REPLACE_OBJECTS=1 TZ=UTC
unset ZIP ZIPOPT UNZIP UNZIPOPT SWIFTPM_BUILD_DIR

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

[[ $# == 0 ]] || fail 'Usage: ./package-release.sh'
commit=$(git rev-parse --verify HEAD)
git diff --quiet && git diff --cached --quiet "$commit" -- ||
    fail 'Commit or set aside tracked changes before packaging.'
[[ ! -L dist && ! -L dist/releases ]] || fail 'Refusing a symbolic link in the release path.'
mkdir -p dist/releases
releases="$(pwd -P)/dist/releases"
stage=$(mktemp -d "$releases/.package.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT

# A separate source tree keeps untracked files, old builds and local SwiftPM settings out.
mkdir "$stage/source" "$stage/output" "$stage/check"
git archive "$commit" -- Info.plist Package.swift Package.resolved build.sh scripts \
    Sources Resources Tests LICENSE | tar -xf - -C "$stage/source"
timestamp=$(git show -s --format=%ct "$commit")
cd "$stage/source"
links=$(find . -type l -print -quit)
[[ -z $links ]] || fail 'Unexpected symbolic link in the build inputs.'
version=$(plutil -extract CFBundleShortVersionString raw -expect string Info.plist)
build=$(plutil -extract CFBundleVersion raw -expect string Info.plist)
number='(0|[1-9][0-9]*)'
[[ $version =~ ^$number\.$number\.$number$ && $build =~ ^[1-9][0-9]*$ ]] ||
    fail 'Expected an X.Y.Z version and positive build number in Info.plist.'
target="$releases/v$version"
[[ ! -e $target && ! -L $target ]] ||
    fail "Release v$version already exists. See docs/packaging.md."

name=$(./scripts/app-name.swift name)
executable=$(plutil -extract CFBundleExecutable raw Info.plist)
app="$name.app"
zip="${name// /-}-$version-arm64.zip"
printf 'Packaging %s %s (build %s) at %s\n' "$name" "$version" "$build" "$commit"
cp Package.resolved "$stage/lock"
swift package --force-resolved-versions resolve
./build.sh
cmp "$stage/lock" Package.resolved

# Strip only the isolated build. Its new signature must seal the final files.
codesign --remove-signature "dist/$app"
xcrun strip -S "dist/$app/Contents/MacOS/$executable"
install -m 644 LICENSE "dist/$app/Contents/Resources/LICENSE.txt"
codesign --force --sign - "dist/$app"
(
    cd dist
    # Use commit time and a stable order. Omit extended fields such as the local UID and GID.
    find "$app" -type f -exec touch -d "$(date -ur "$timestamp" +%FT%TZ)" {} +
    find "$app" -type f | LC_ALL=C sort | /usr/bin/zip -Xq "$stage/output/$zip" -@
)
unzip -q "$stage/output/$zip" -d "$stage/check"
bundle="$stage/check/$app"
binary="$bundle/Contents/MacOS/$executable"
codesign --verify --deep --strict "$bundle"
[[ -x $binary && $(lipo -archs "$binary") == arm64 ]] || fail 'Expected an arm64 executable.'
minimum=$(plutil -extract LSMinimumSystemVersion raw Info.plist)
deployment=$(xcrun vtool -show-build "$binary" | awk '/platform| minos / {print $2}')
[[ $deployment == "MACOS"$'\n'"$minimum" ]] || fail 'The minimum macOS versions disagree.'
otool -L "$binary" | awk '
    NR > 1 && $1 !~ /^\/(usr\/lib|System\/Library)\// { bad = 1 }
    $1 == "/usr/lib/libsqlite3.dylib" { sqlite = 1 }
    END { exit bad || !sqlite }
' || fail 'Expected macOS libraries including system SQLite.'
swift scripts/verify-release.swift "$bundle"

cd "$stage/output"
printf '%s\n' "$commit" > commit.txt
shasum -a 256 "$zip" > "$zip.sha256"
shasum -a 256 -c "$zip.sha256"
# Save all three files together, even if another run finished while we built.
swift - "$stage/output" "$target" <<'SWIFT'
import Darwin
let args = CommandLine.arguments
guard renamex_np(args[1], args[2], UInt32(RENAME_EXCL | RENAME_NOFOLLOW_ANY)) == 0 else {
    perror("Could not save this release")
    exit(1)
}
SWIFT
printf 'Packaged dist/releases/v%s/%s\n' "$version" "$zip"
