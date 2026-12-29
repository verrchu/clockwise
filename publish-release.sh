#!/bin/sh
set -eu
cd "$(dirname "$0")"

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

case "$#:$*" in
    0:|1:--dry-run) upload=no ;;
    1:--upload) upload=yes ;;
    *) fail "Usage: ./publish-release.sh [--dry-run | --upload]" ;;
esac

repo=verrchu/clockwise
origin=$(git remote get-url origin 2>/dev/null) || fail "No origin configured."
case "${origin%.git}" in
    "git@github.com:$repo"|"ssh://git@github.com/$repo"|"https://github.com/$repo") ;;
    *) fail "Expected origin to point to github.com/$repo." ;;
esac
sha=$(git rev-parse --verify HEAD)
git diff --quiet HEAD -- || fail "Use a clean checkout of the reviewed commit."
name=$(./scripts/app-name.swift name)
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
case "$version" in *[!0-9.]*) fail "Invalid release version." ;; esac
printf '%s\n' "$version" | grep -Eq '^(0|[1-9][0-9]*)(\.(0|[1-9][0-9]*)){2}$' ||
    fail "Expected a release version like 1.2.3."

tag="v$version"
zip="$(printf '%s' "$name" | tr ' ' '-')-$version-arm64.zip"
dir="$(pwd -P)/dist/releases/$tag"

# Validate and upload private copies of the same two assets. Never expand a wildcard.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for file in "$zip" "$zip.sha256" commit.txt; do
    path="$dir/$file"
    [ -s "$path" ] && [ -f "$path" ] && [ "$(realpath "$path")" = "$path" ] ||
        fail "Missing or linked $file. Check the package for $tag."
    cp "$path" "$tmp/"
done
cp Info.plist "$tmp/"
cd "$tmp"
printf '%s\n' "$sha" | cmp -s - commit.txt || fail "Package and checkout commits differ."
sum=$(shasum -a 256 "$zip")
printf '%s\n' "$sum" | cmp -s - "$zip.sha256" || fail "Invalid ZIP checksum or filename."
executable=$(plutil -extract CFBundleExecutable raw Info.plist)
unzip -tqq "$zip" </dev/null >/dev/null 2>&1 &&
    tar -tf "$zip" > entries 2>/dev/null &&
    awk -v root="$name.app/" 'index($0, root) != 1 || /\/\.\.\// || seen[$0]++ { exit 1 }' entries &&
    grep -Fxq "$name.app/Contents/MacOS/$executable" entries ||
    fail "Expected a valid ZIP containing only the app."
tar -xOf "$zip" "$name.app/Contents/Info.plist" > bundled.plist 2>/dev/null &&
    cmp -s Info.plist bundled.plist || fail "The ZIP does not match the app and version."
checksum_sum=$(shasum -a 256 "$zip.sha256")

printf 'Draft for %s at %s\nCommit %s\n%s\n%s\n' "$repo" "$tag" "$sha" "$sum" "$checksum_sum"
printf 'URL after publication only\nhttps://github.com/%s/releases/download/%s/%s\n' \
    "$repo" "$tag" "$zip"
if [ "$upload" = no ]; then
    printf 'Preview only. No upload or publication.\n'
    exit 0
fi

export GH_HOST=github.com GH_PROMPT_DISABLED=1
api() {
    endpoint=$1
    query=$2
    shift 2
    gh api --hostname github.com "repos/$repo$endpoint" --jq "$query" "$@" 2>/dev/null
}

# GitHub only lists draft releases for callers with push access. Pin the destination
# and commit even when the local gh configuration has different defaults.
command -v gh >/dev/null || fail "Install GitHub CLI to upload a draft."
destination=$(api '' 'select(.id == 1509185839 and .permissions.push) | .full_name') &&
    [ "$destination" = "$repo" ] || fail "Check the destination and GitHub CLI write access."
base=$(api "/compare/$sha...main" '.merge_base_commit.sha') &&
    [ "$base" = "$sha" ] || fail "The source commit must be on upstream main."
target=$(api '/tags?per_page=100' ".[] | select(.name == \"$tag\") | .commit.sha" --paginate) ||
    fail "Could not check upstream tags."
[ -z "$target" ] || [ "$target" = "$sha" ] || fail "The existing tag points elsewhere."
releases='/releases?per_page=100'
match=".[] | select(.tag_name == \"$tag\")"
existing=$(api "$releases" "$match | .id" --paginate) || fail "Could not check releases."
[ -z "$existing" ] || fail "A draft or release for $tag already exists."

notes="$name $version for Apple silicon, built from $sha.

The app is ad hoc signed. It has no Apple notarization. Gatekeeper may block first launch."
recover() {
    fail "Could not verify the draft. Inspect $tag and its assets on GitHub before retrying."
}
gh release create "$tag" "$zip" "$zip.sha256" --draft --target "$sha" \
    --repo "github.com/$repo" --title "$name $version" --notes "$notes" >/dev/null 2>&1 ||
    recover

# Creating the draft and uploading each file are separate requests.
actual=$(api "$releases" "$match |
    select(.draft and .target_commitish == \"$sha\" and (.assets | length) == 2) |
    .assets | sort_by(.name)[] | select(.state == \"uploaded\") |
    [.digest, .name] | join(\"  \")" --paginate) || recover
expected=$(printf 'sha256:%s\nsha256:%s\n' "$sum" "$checksum_sum")
[ "$actual" = "$expected" ] || recover
printf 'Verified unpublished draft %s and both uploaded files.\n' "$tag"
