#!/bin/sh
set -eu
cd "$(dirname "$0")"

. ./scripts/bundle.sh
app="dist/$name.app"
can_build_here() {
    [ ! -L dist ] && [ ! -L "$app" ] || return 1
    [ -e "$app" ] || return 0
    is_project_app "$app"
}
if ! can_build_here; then
    printf 'Refusing to overwrite an unrelated item or link at %s.\n' "$app" >&2
    exit 1
fi

swift build --configuration release --product "$product"
bin_dir=$(swift build --configuration release --show-bin-path)
executable="$app/Contents/MacOS/$product"
icon="$app/Contents/Resources/$icon_file"
notice="$app/Contents/Resources/GRDB-LICENSE.txt"
grdb="$bin_dir/GRDB_GRDB.bundle"
bundle="$app/Contents/Resources/GRDB_GRDB.bundle"
if [ -x "$executable" ] && [ "$executable" -nt "$bin_dir/$product" ] &&
    cmp -s Info.plist "$app/Contents/Info.plist" && cmp -s "Resources/$icon_file" "$icon" &&
    cmp -s Resources/GRDB-LICENSE.txt "$notice" && diff -qr "$grdb" "$bundle" >/dev/null 2>&1 &&
    codesign --verify --strict "$app"; then
    printf 'Up to date: %s\n' "$app"
    exit 0
fi

if ! can_build_here; then
    printf 'The build destination changed. Check %s and try again.\n' "$app" >&2
    exit 1
fi
if [ -e "$app" ]; then require_idle_app "$app"; fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 644 Info.plist "$app/Contents/Info.plist"
install -m 644 "Resources/$icon_file" "$icon"
install -m 644 Resources/GRDB-LICENSE.txt "$notice"
ditto "$grdb" "$bundle"
install -m 755 "$bin_dir/$product" "$executable"
codesign --force --sign - "$app"
# macOS can keep showing the cached icon until the bundle directory changes.
touch "$app"
printf 'Built %s\n' "$app"
