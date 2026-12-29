#!/bin/bash
set -eu
cd "$(dirname "$0")/.."

# Discard even a parent hook's index, repository settings and commit identities.
for name in "${!GIT_@}"; do unset "$name"; done
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null
tmp=$(mktemp -d "${TMPDIR:-/tmp}/Clockwise format.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
repo="$tmp/main"
git init -q --template= -b main "$repo"
mkdir "$repo/.githooks" "$tmp/bin"
cp .githooks/pre-commit "$repo/.githooks/"
cp .swift-format "$repo/"
cd "$repo"
git config user.name Example
git config user.email example@example.invalid
git config core.hooksPath .githooks

expect_rejection() {
    local tree
    tree=$(git write-tree)
    git diff --binary >"$tmp/before"
    if PATH="${2:-$PATH}" git commit -qm "$1" >"$tmp/log" 2>&1; then
        printf 'Unexpected commit during %s\n' "$1" >&2
        exit 1
    fi
    grep -q 'swift format format --in-place' "$tmp/log" || { cat "$tmp/log" >&2; exit 1; }
    test "$(git write-tree)" = "$tree"
    git diff --binary >"$tmp/after"
    cmp "$tmp/before" "$tmp/after"
}

# A formatted working copy cannot rescue an unformatted staged manifest.
printf 'let answer=42\n' >"$tmp/unformatted"
printf 'let answer = 42\n' >"$tmp/formatted"
cp "$tmp/unformatted" Package.swift
git add .
cp "$tmp/formatted" Package.swift
expect_rejection 'Partial staging'
git add Package.swift
cp "$tmp/unformatted" Package.swift
git commit -qm 'Formatted retry'
git show HEAD:Package.swift >"$tmp/committed"
cmp "$tmp/formatted" "$tmp/committed"
cmp "$tmp/unformatted" Package.swift
.githooks/pre-commit --all

# Without Swift, ordinary files, deletions and symlinks still commit.
for tool in git mktemp rm cmp; do ln -s "$(command -v "$tool")" "$tmp/bin/"; done
git mv Package.swift Notes.txt
ln -s Notes.txt Link.swift
git add Notes.txt Link.swift
PATH="$tmp/bin" git commit -qm 'No Swift blobs'

# Rename the unformatted file in a linked worktree, then fix only its staged contents.
git worktree add -q -b feature "$tmp/linked"
cd "$tmp/linked"
file=$'-A name\twith a\nnewline.swift'
git mv -- Notes.txt "$file"
expect_rejection 'Renamed source'
printf '{"indentation":{"spaces":2}}\n' >.swift-format
printf 'func run() {\n  print(1)\n}\n' >"$file"
git add -- .swift-format "$file"
printf 'invalid\n' >.swift-format
expect_rejection 'Missing Swift' "$tmp/bin"
# Even byte-identical output cannot excuse a nonzero formatter exit.
printf '#!/bin/sh\n/bin/cat "$5"\nexit 1\n' >"$tmp/bin/swift"
chmod +x "$tmp/bin/swift"
expect_rejection 'Failing Swift' "$tmp/bin"
git commit -qm 'Staged configuration'
grep -qx invalid .swift-format
git restore .swift-format
.githooks/pre-commit main
.githooks/pre-commit --all

# Exercise the review command against a clean index containing an unformatted change.
cp "$tmp/unformatted" "$file"
git add -- "$file"
git -c core.hooksPath=/dev/null commit -qm 'Simulate an unchecked commit'
if .githooks/pre-commit main >"$tmp/log" 2>&1; then exit 1; fi
grep -q 'needs formatting' "$tmp/log"

# Match the single-commit checkout in Actions. Check the index even with no staged diff.
git clone -q --no-local --depth 1 --branch feature "$repo" "$tmp/shallow"
cd "$tmp/shallow"
git switch -q --detach
test "$(git rev-parse --is-shallow-repository)" = true
.githooks/pre-commit
if .githooks/pre-commit --all >"$tmp/log" 2>&1; then exit 1; fi
grep -q 'needs formatting' "$tmp/log"
test -z "$(git status --porcelain)"
if PATH="$tmp/bin" .githooks/pre-commit --all >"$tmp/log" 2>&1; then exit 1; fi
grep -q 'Check Swift' "$tmp/log"
printf 'Swift formatting checks passed.\n'
