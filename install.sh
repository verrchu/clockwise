#!/bin/sh
set -eu
cd "$(dirname "$0")"

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

is_stopwatch() {
    info="$1/Contents/Info.plist"
    binary="$1/Contents/MacOS/Stopwatch"
    # Both files must belong to this bundle, without links through another directory.
    [ ! -L "$1" ] && [ -f "$info" ] && [ "$(realpath "$info")" = "$info" ] &&
        [ -f "$binary" ] && [ -x "$binary" ] && [ "$(realpath "$binary")" = "$binary" ] &&
        [ "$(plutil -extract CFBundleIdentifier raw "$info")" = com.github.verrchu.stopwatch ] &&
        [ "$(plutil -extract CFBundlePackageType raw "$info")" = APPL ] &&
        [ "$(plutil -extract CFBundleExecutable raw "$info")" = Stopwatch ]
}

[ -n "${HOME:-}" ] && [ "${HOME#/}" != "$HOME" ] && [ -d "$HOME" ] && [ ! "$HOME" -ef / ] ||
    fail "Set HOME to your home folder."

name=$(./scripts/app-name.swift name)
./build.sh
[ ! -L "$HOME/Applications" ] || fail "Your Applications folder is a symbolic link."
mkdir -p "$HOME/Applications"
apps=$(realpath "$HOME/Applications")
target="$apps/$name.app"
stage=$(mktemp -d "$apps/.Stopwatch.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/$name.app"
ditto "dist/$name.app" "$app"
is_stopwatch "$app" && cmp -s Info.plist "$app/Contents/Info.plist" ||
    fail "The build does not match the $name app."
codesign --verify --strict "$app"

previous=''
if [ -L "$target" ] || [ -e "$target" ]; then
    previous=$(stat -f %i "$target")
    is_stopwatch "$target" || fail "Refusing to overwrite an unrelated item or link at $target."
    # Match the mapped executable, even when another copy has the same process name.
    if report=$(/usr/sbin/lsof -a -d txt -- "$target/Contents/MacOS/Stopwatch" 2>&1); then
        fail "$name is running. Older versions lose unsaved tasks and readings on quit.
When ready, choose Quit in the $name menu and run ./install.sh again."
    else
        # No matches is exit 1 with no output. Stop on any diagnostic.
        [ "$?" -eq 1 ] && [ -z "$report" ] || fail "Could not check whether $name is running."
    fi
fi

# Catch previous product names by identity, including copies renamed in Finder.
for other in "$apps"/*.[Aa][Pp][Pp]; do
    [ "$other" != "$target" ] && [ -f "$other/Contents/Info.plist" ] || continue
    id=$(plutil -extract CFBundleIdentifier raw "$other/Contents/Info.plist" 2>/dev/null || true)
    if [ "$id" = com.github.verrchu.stopwatch ]; then
        fail "Found another copy at $other. Quit it and move it out of your Applications folder,
then run ./install.sh again. Your saved tasks stay in Application Support."
    fi
done

# Swap whole bundles atomically. The old copy goes into the temporary folder for cleanup.
swift - "$app" "$target" "$previous" <<'SWIFT'
import Darwin

let source = CommandLine.arguments[1]
let target = CommandLine.arguments[2]
let previous = CommandLine.arguments[3]
var flags = RENAME_EXCL
if !previous.isEmpty {
    var current = stat()
    guard lstat(target, &current) == 0, String(current.st_ino) == previous else {
        fputs("The installation changed. Run ./install.sh again.\n", stderr)
        exit(1)
    }
    flags = RENAME_SWAP
}
guard renamex_np(source, target, UInt32(flags | RENAME_NOFOLLOW_ANY)) == 0 else {
    perror("Could not install the app")
    exit(1)
}
SWIFT
printf 'Installed %s\n' "$target"
