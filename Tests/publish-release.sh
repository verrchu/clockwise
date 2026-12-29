#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

tmp=$(mktemp -d "${TMPDIR:-/tmp}/Draft upload.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin" "$tmp/source"
cp -R scripts Info.plist publish-release.sh "$tmp/source/"
cd "$tmp/source"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
git init -q
git remote add origin https://github.com/verrchu/clockwise.git
plutil -replace CFBundleName -string 'Example Timer' Info.plist
plutil -replace CFBundleDisplayName -string 'Example Timer' Info.plist
plutil -replace CFBundleShortVersionString -string 1.2.3 Info.plist
git add .
git -c user.name=Tester -c user.email=test@example.invalid commit -qm 'Test fixture'
sha=$(git rev-parse HEAD)
dir="$PWD/dist/releases/v1.2.3"
zip=Example-Timer-1.2.3-arm64.zip
mkdir -p "$dir" 'Example Timer.app/Contents/MacOS'
cp Info.plist 'Example Timer.app/Contents/'
executable=$(plutil -extract CFBundleExecutable raw Info.plist)
touch "Example Timer.app/Contents/MacOS/$executable"
printf '%s\n' "$sha" > "$dir/commit.txt"
package() {
    if [ -f "$dir/$zip" ]; then unlink "$dir/$zip"; fi
    ditto -c -k --norsrc --keepParent 'Example Timer.app' "$dir/$zip"
    (cd "$dir" && shasum -a 256 "$zip" > "$zip.sha256")
}
package

# Use an isolated CLI and evaluate the same jq filters as the real calls. These
# tests never require credentials or contact GitHub.
export fixture="$tmp" fixture_sha="$sha" fixture_zip="$zip" fixture_dir="$dir"
export PATH="$tmp/bin:/usr/bin:/bin:/usr/sbin:/sbin"
unset GH_TOKEN GITHUB_TOKEN
cat > "$tmp/bin/gh" <<'STUB'
#!/bin/sh
set -eu
tmp=$fixture
sha=$fixture_sha
zip=$fixture_zip
dir=$fixture_dir
echo "$1" >> "$tmp/calls"
[ "$GH_HOST" = github.com ]
if [ "$1" = release ]; then
    [ "$#" = 14 ]
    [ "$1 $2 $3 $4 $5" = "release create v1.2.3 $zip $zip.sha256" ]
    [ "$6 $7 $8 $9 ${10}" = "--draft --target $sha --repo github.com/verrchu/clockwise" ]
    [ "${11} ${12} ${13}" = "--title Example Timer 1.2.3 --notes" ]
    cmp "$zip" "$dir/$zip"
    cmp "$zip.sha256" "$dir/$zip.sha256"
    case "${14}" in *'ad hoc'*'Gatekeeper'*) ;; *) exit 1 ;; esac
    touch "$tmp/created"
    if [ "$scenario" = failed ]; then echo 'private detail' >&2; exit 1; fi
    exit 0
fi
[ "$1 $2 $3 $5" = 'api --hostname github.com --jq' ]
repo=repos/verrchu/clockwise
case "$4" in
    "$repo")
        if [ "$scenario" = unauthenticated ]; then echo 'private detail' >&2; exit 1; fi
        id=1509185839
        if [ "$scenario" = wrongrepo ]; then id=1; fi
        push=true
        if [ "$scenario" = readonly ]; then push=false; fi
        input="{\"id\":$id,\"permissions\":{\"push\":$push},\"full_name\":\"verrchu/clockwise\"}"
        ;;
    "$repo/compare/$sha...main")
        if [ "$scenario" = missing ]; then exit 1; fi
        input="{\"merge_base_commit\":{\"sha\":\"$sha\"}}"
        ;;
    "$repo/tags?per_page=100")
        [ "$7" = --paginate ]
        input='[]'
        case "$scenario" in
            wrongtag) input='[{"name":"v1.2.3","commit":{"sha":"other"}}]' ;;
            tagged) input="[{\"name\":\"v1.2.3\",\"commit\":{\"sha\":\"$sha\"}}]" ;;
        esac
        ;;
    "$repo/releases?per_page=100")
        [ "$7" = --paginate ]
        input='[{"id":1,"tag_name":"v1.2.2"}]'
        if [ "$scenario" = duplicate ]; then
            input='[{"id":2,"tag_name":"v1.2.3","draft":true}]'
        elif [ "$scenario" = published ]; then
            input='[{"id":2,"tag_name":"v1.2.3","draft":false}]'
        elif [ -f "$tmp/created" ]; then
            digest=$(shasum -a 256 "$zip" | cut -d' ' -f1)
            sidecar=$(shasum -a 256 "$zip.sha256" | cut -d' ' -f1)
            input=$(jq -n --arg zip "$zip" --arg digest "$digest" --arg sidecar "$sidecar" \
                --arg sha "$sha" --arg scenario "$scenario" '
                [{tag_name:"v1.2.3", draft:true, target_commitish:$sha, assets:[
                    {name:($zip+".sha256"), digest:("sha256:"+$sidecar), state:"uploaded"},
                    {name:$zip, digest:("sha256:"+$digest), state:"uploaded"}
                ]}] | if $scenario=="partial" then del(.[0].assets[1])
                elif $scenario=="corrupt" then .[0].assets[0].digest="wrong"
                elif $scenario=="wrongtarget" then .[0].target_commitish="main"
                elif $scenario=="public" then .[0].draft=false else . end')
        fi
        ;;
    *) exit 1 ;;
esac
printf '%s\n' "$input" | jq -r "$6"
STUB
chmod +x "$tmp/bin/gh"
test "$(command -v gh)" = "$tmp/bin/gh"

refuse() {
    if ./publish-release.sh "$@" > "$tmp/output" 2>&1; then
        echo "Unexpected success for $*"
        exit 1
    fi
    if grep -Eq 'private detail|Verified unpublished' "$tmp/output"; then
        echo 'Unexpected output on failure'
        exit 1
    fi
}

./publish-release.sh > "$tmp/preview"
./publish-release.sh --dry-run | cmp - "$tmp/preview"
grep -Fq "https://github.com/verrchu/clockwise/releases/download/v1.2.3/$zip" "$tmp/preview"
grep -Fq "$sha" "$tmp/preview"
grep -Fq "$(cat "$dir/$zip.sha256")" "$tmp/preview"
refuse --publish
refuse --upload extra
git remote set-url origin https://github.com/example/other.git
refuse --upload
git remote set-url origin git@github.com:verrchu/clockwise.git
printf '\n' >> Info.plist
refuse --upload
cp 'Example Timer.app/Contents/Info.plist' Info.plist
printf 'stale\n' > "$dir/commit.txt"
refuse --upload
printf '%s\n' "$sha" > "$dir/commit.txt"
mv "$dir/$zip" "$tmp/old.zip"
refuse --upload
ln -s "$tmp/old.zip" "$dir/$zip"
refuse --upload
unlink "$dir/$zip"
mv "$tmp/old.zip" "$dir/$zip"
cp "$dir/$zip.sha256" "$tmp/checksum"
sed 's/Example-Timer/Wrong-Name/' "$tmp/checksum" > "$dir/$zip.sha256"
refuse --upload
cp "$tmp/checksum" "$dir/$zip.sha256"
printf 'changed' >> "$dir/$zip"
refuse --upload
plutil -replace CFBundleShortVersionString -string 9.9.9 'Example Timer.app/Contents/Info.plist'
package
refuse --upload
cp Info.plist 'Example Timer.app/Contents/'
mv "Example Timer.app/Contents/MacOS/$executable" "$tmp/executable"
package
refuse --upload
mv "$tmp/executable" "Example Timer.app/Contents/MacOS/$executable"
package
(cd "$dir" && /usr/bin/zip -q "$zip" commit.txt && shasum -a 256 "$zip" > "$zip.sha256")
refuse --upload
package
test ! -f "$tmp/calls"

export scenario GH_HOST=example.invalid
for scenario in wrongrepo unauthenticated readonly missing wrongtag duplicate published; do
    refuse --upload
    test ! -f "$tmp/created"
done
for scenario in failed partial corrupt wrongtarget public; do
    refuse --upload
    test -f "$tmp/created"
    unlink "$tmp/created"
done
for scenario in success tagged; do
    ./publish-release.sh --upload > "$tmp/output"
    grep -q 'Verified unpublished draft' "$tmp/output"
    unlink "$tmp/created"
done
test -z "$(git tag --list)"
test -z "$(git diff HEAD --stat)"
echo 'Draft upload checks passed.'
