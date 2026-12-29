# Upload a release draft

Use the [packager](https://github.com/verrchu/clockwise/issues/176) on a clean checkout of
the reviewed commit. Keep that checkout and the package together. The uploader never rebuilds
the app. Review the package contents and release notes for public sharing before you upload.

## Preview offline

Run `./publish-release.sh` or `./publish-release.sh --dry-run` from the repository root.
Neither command needs GitHub CLI, credentials or network access.

The script reads the app name and version from `Info.plist`. For version `X.Y.Z`, the directory
`dist/releases/vX.Y.Z/` must contain these files. Replace spaces in the app name with hyphens
in both filenames.

| File | Contents | Destination |
| --- | --- | --- |
| `<Name>-X.Y.Z-arm64.zip` | Packaged app for Apple silicon | Draft asset |
| `<Name>-X.Y.Z-arm64.zip.sha256` | SHA-256 checksum line | Draft asset |
| `commit.txt` | Full Git commit SHA and newline | Local only |

The checksum line contains the lowercase digest, two spaces, the ZIP filename and a newline.
The preview checks the origin, clean tracked files, source SHA, checksum, archive structure
and bundled app metadata. It prints the repository, version tag, commit, asset names, both
digests and the ZIP URL that would work after publication. Match the SHA against the reviewed
revision. A local checksum alone cannot prove who built the package.

## Upload only with approval

With [GitHub CLI](https://cli.github.com/manual/gh_release_create) authenticated to GitHub.com
and write access to `verrchu/clockwise`, run `./publish-release.sh --upload`. This is the only
mode that contacts GitHub. It repeats the local checks, verifies the upstream repository ID,
checks that the commit is on `main` and rejects a conflicting tag or an existing draft or
release for the version.

The script requests an unpublished draft targeting the exact SHA. It verifies the returned
draft state, target and both [asset digests](https://docs.github.com/en/rest/releases/assets).
The release notes disclose the ad hoc signature and lack of Apple notarization. Gatekeeper
may block first launch, including after a Homebrew installation.

If a request fails, a partial draft may remain. Open
[Releases](https://github.com/verrchu/clockwise/releases) while signed in with write access.
Check the tag, target, draft state, filenames and SHA-256 digests against the offline preview.
Leave any published release untouched. If an incomplete draft exists, ask the owner to review
it and approve cleanup before retrying. The script never deletes drafts, replaces assets,
moves tags or publishes.

A draft URL cannot serve a public cask. After separate approval and publication, verify the
public download against the preview and use the exact ZIP URL and ZIP SHA-256 for the
[tap](https://github.com/verrchu/clockwise/issues/174).

Run `./Tests/publish-release.sh` to exercise these paths with a temporary package and a local
stand-in for GitHub CLI. The tests use the system `jq` to evaluate API filters offline.
