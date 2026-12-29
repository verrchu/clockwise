# Shared by build.sh and install.sh from the repository root.
# The display name can change independently of the executable and bundle identifier.
name=$(./scripts/app-name.swift name)
bundle_id=$(plutil -extract CFBundleIdentifier raw Info.plist)
product=$(plutil -extract CFBundleExecutable raw Info.plist)
icon_file=$(plutil -extract CFBundleIconFile raw Info.plist)

is_project_app() {
    [ -d "$1" ] && [ ! -L "$1" ] || return 1
    links=$(find "$1" \( -type l -o \( -type f -links +1 \) \) -print -quit) || return 1
    info="$1/Contents/Info.plist"
    binary="$1/Contents/MacOS/$product"
    [ -z "$links" ] && [ -f "$info" ] && [ -f "$binary" ] && [ -x "$binary" ] &&
        [ "$(plutil -extract CFBundleIdentifier raw "$info")" = "$bundle_id" ] &&
        [ "$(plutil -extract CFBundlePackageType raw "$info")" = APPL ] &&
        [ "$(plutil -extract CFBundleExecutable raw "$info")" = "$product" ]
}

require_idle_app() {
    # Match the mapped executable, even when another copy has the same process name.
    if report=$(/usr/sbin/lsof -a -d txt -- "$1/Contents/MacOS/$product" 2>&1); then
        printf '%s is running. When ready, choose Quit in its menu and try again.\n' "$name" >&2
        exit 1
    else
        # No matches is exit 1 with no output. Stop on any diagnostic.
        [ "$?" -eq 1 ] && [ -z "$report" ] && return 0
        printf 'Could not check whether %s is running.\n' "$name" >&2
        exit 1
    fi
}
