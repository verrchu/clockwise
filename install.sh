#!/bin/sh
set -eu
cd "$(dirname "$0")"

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

[ -n "${HOME:-}" ] && [ "${HOME#/}" != "$HOME" ] && [ -d "$HOME" ] && [ ! "$HOME" -ef / ] ||
    fail "Set HOME to your home folder."

. ./scripts/bundle.sh
./build.sh
[ ! -L "$HOME/Applications" ] || fail "Your Applications folder is a symbolic link."
mkdir -p "$HOME/Applications"
apps=$(realpath "$HOME/Applications")
target="$apps/$name.app"
stage=$(mktemp -d "$apps/.Clockwise.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/$name.app"
ditto "dist/$name.app" "$app"
is_project_app "$app" && cmp -s Info.plist "$app/Contents/Info.plist" ||
    fail "The build does not match the $name app."
codesign --verify --strict "$app"

previous=''
if [ -L "$target" ] || [ -e "$target" ]; then
    previous=$(stat -f %i "$target")
    is_project_app "$target" || fail "Refusing to overwrite an unrelated item or link at $target."
    require_idle_app "$target"
fi

# Catch previous product names by identity, including copies renamed in Finder.
for other in "$apps"/*.[Aa][Pp][Pp]; do
    [ "$other" != "$target" ] && [ -f "$other/Contents/Info.plist" ] || continue
    id=$(plutil -extract CFBundleIdentifier raw "$other/Contents/Info.plist" 2>/dev/null || true)
    if [ "$id" = "$bundle_id" ]; then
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
