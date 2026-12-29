#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

for name in "${!GIT_@}"; do unset "$name"; done
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
tmp=$(mktemp -d "${TMPDIR:-/tmp}/Package test.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
repo="$tmp/Example project"
git init -q --template= -b main "$repo"
mkdir "$repo/docs"
cp docs/database.md "$repo/docs/"
cp -R scripts README.md CHANGELOG.md Package.swift Package.resolved Info.plist Resources \
    Sources Tests build.sh package-release.sh LICENSE "$repo"
cd "$repo"
git config user.name Example
git config user.email example@example.invalid

expect_failure() {
    local reason=$1
    shift
    if ./package-release.sh "$@" >"$tmp/log" 2>&1; then
        printf 'Expected rejection for %s.\n' "$reason" >&2
        exit 1
    fi
    grep -Fq "$reason" "$tmp/log" || { cat "$tmp/log" >&2; exit 1; }
}

./scripts/app-name.swift apply 'Example Timer' >/dev/null
plutil -replace CFBundleShortVersionString -string '../invalid' Info.plist
git add .
git commit -qm '[tooling] Exercise invalid versions' -m 'Use an isolated fixture.'
expect_failure 'Usage:' 1.0.0
expect_failure 'X.Y.Z'
plutil -replace CFBundleShortVersionString -string '2.3.4' Info.plist
expect_failure 'tracked changes'
plutil -replace CFBundleVersion -string 0 Info.plist
git commit -qam '[tooling] Exercise invalid builds' -m 'Use a zero build number.'
expect_failure 'positive build number'
plutil -replace CFBundleVersion -string 42 Info.plist
git commit -qam '[tooling] Prepare a test release' -m 'Build a renamed app.'

release=dist/releases/v2.3.4
zip=Example-Timer-2.3.4-arm64.zip
mkdir "$release"
expect_failure 'already exists'
rmdir "$release"
ln -s "$tmp/absent" "$release"
expect_failure 'already exists'
unlink "$release"
rmdir dist/releases
ln -s "$tmp" dist/releases
expect_failure 'symbolic link'
unlink dist/releases

# Untracked sources would break a build from the working directory. Leave stale app data too.
app='Example Timer.app'
exe=$(plutil -extract CFBundleExecutable raw Info.plist)
printf '#error("unexpected source")\n' >"Sources/$exe/Unexpected.swift"
mkdir -p "dist/$app"
printf 'sample' >"dist/$app/tracking.sqlite"
./package-release.sh
[[ $(cat "dist/$app/tracking.sqlite") == sample ]]
[[ $(ls -A dist/releases) == v2.3.4 ]]
[[ $(ls -A "$release" | wc -l) -eq 3 ]]
expect_failure 'already exists'
git rev-parse HEAD | cmp - "$release/commit.txt"
(cd "$release" && shasum -a 256 "$zip" | cmp - "$zip.sha256")
unzip -q "$release/$zip" -d "$tmp/download"
[[ $(ls -A "$tmp/download") == "$app" ]]
bundle="$tmp/download/$app"
codesign --verify --deep --strict "$bundle"
cmp Info.plist "$bundle/Contents/Info.plist"
cmp LICENSE "$bundle/Contents/Resources/LICENSE.txt"
[[ ! -e "$bundle/tracking.sqlite" && -x "$bundle/Contents/MacOS/$exe" ]]
printf 'Packaging checks passed.\n'
