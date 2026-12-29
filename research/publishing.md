# Publishing Clockwise on macOS

**27 December 2026 · [Research #131][issue] for [publishing #130][parent].**

**Update, 29 December 2026.** [Install from Homebrew or source](../README.md#installation).
The maintainer’s [personal tap][tap] distributes the [same ZIP as GitHub Releases][release].
Homebrew installed v0.1.0, but the macOS security assessment (`spctl`) rejected the app.
[Build from source](../README.md#build-from-source) for a normal first launch. The cost
comparison below describes the original proposal for a notarized download.

**Start with tagged source releases and a small project page.** This costs $0 and requires
no Apple developer enrollment. If a ready-to-open app is worth **US$99 a year**, add a
Download button and a Homebrew cask in a separate repository (a *tap*). Both can use
**one notarized ZIP**. GitHub Releases can host it without making people navigate GitHub.

## What each route costs

These annual budgets assume an existing M-series Mac and free hosting. GitHub Releases
and a public Homebrew tap are free. **One Apple membership covers all the $99 rows.**
Those routes assume a binary that opens under default macOS security settings. Clockwise
itself is free to every user.

| Route | Publisher cost | What the user does |
| --- | --- | --- |
| Tagged source and installer | $0 | Build locally and rerun the installer to update |
| Project Homebrew source formula | $0 | Trust a recipe and compile on each install or update |
| MacPorts source port | $0 | Install MacPorts and build via its package manager |
| GitHub Release with a ready-to-open ZIP | $99 | Download, unzip and replace the app |
| Direct download from a project page | $99 | Same ZIP and update process |
| Project Homebrew cask | $99 | Install from the tap and upgrade with Homebrew |
| Official Homebrew cask | $99 | Use the shorter package name if accepted |
| Direct download with Sparkle updates | $99 | Download once and opt in to updates |
| Mac App Store | $99 | Sign in to Apple and let the Store install and update |

### What the $99 buys

- [Apple Developer Program enrollment][enroll] requires an Apple Account, two-factor
  authentication and identity checks. Local prices vary. Eligible nonprofits, accredited
  schools and government entities can request a waiver. Open-source status alone does
  not qualify an individual.
- Membership provides [Developer ID][id] and Apple's [notary service][renew]. The current
  [build](../build.sh) signs locally. The checked arm64 bundle had an ad hoc signature and
  a macOS 26 minimum. Uploading it costs $0, but [Gatekeeper][gatekeeper] can stop it on
  first open regardless of host, archive format or checksum.
- Budget for renewal to notarize updates and keep a Store listing available. If membership
  lapses, [existing Developer ID builds][existing] can still run. The same membership allows
  [free App Store distribution][free] without a paid-app agreement or sales commission.
  Users need no Apple or GitHub login for a public direct download. Clockwise itself stays
  offline, free of accounts and free of telemetry.

## Start without an Apple developer account

**Source.** Link from the project page to a reviewed tag. Use [Command Line Tools][clt]
or Xcode with Swift 6.2+ and the macOS 26+ SDK. Apple may request sign-in to download
tools from its developer site. On macOS 26+, check out the tag, inspect it and run
`./install.sh`. The first build fetches [GRDB](../Package.resolved). Quit Clockwise,
check out the next tag and rerun the installer to update `~/Applications/Clockwise.app`.

**Homebrew from source.** A [tap][taps] could build pinned sources with Swift, keep
the bundle in the formula's [installation directory][formula] and supply a launcher.
Test Swift dependency fetching, Finder discovery and upgrades first.
Homebrew [excludes][core] native Mac app bundles as the primary output of a core formula.

[MacPorts][ports] could build from a Portfile into [its Applications folder][portguide].
It typically needs administrator access. Both source recipes require ongoing maintenance
and reach people already able to run the installer. Neither has been prototyped.

## One download, several ways to find it

**Hosting.** A publisher with a [free GitHub account][github] can attach a versioned ZIP
to a [public release][releases]. Each asset must be under 2 GiB. GitHub lists no total
release size or bandwidth cap. The automatic source ZIP contains no built app.
A [GitHub Pages][pages] front page is free for this public repository, with a 1 GB site
limit and a soft 100 GB monthly bandwidth limit. Link to the asset directly.

For hosting independent of GitHub, a [Cloudflare Pages][cloudflare] account offers a free
site with up to 500 builds a month and a **25 MiB per-file limit**. Check the final ZIP
against that limit. Keep old versioned URLs working for package upgrades. Both hosts offer
a free default address. A custom domain is optional. For example, [Porkbun][domain]
lists $11.81 per year to register or renew a standard `.com`. Prices vary.

**Release.** Follow the [packaging checklist](macos-distribution.md#proposed-first-release).
Sign with Developer ID Application, enable Hardened Runtime, notarize and staple the ticket.
Use a [Keychain profile][notary] for notarization. Keep keys out of untrusted builds.
Include the GRDB notice, publish the ZIP's SHA-256 and consider [immutable releases][immutable].
[Standard GitHub runners][runners] include `macos-26` on arm64 at $0 for a public repository.
[CI/CD #132][ci] is separate.

**Manual updates.** Quit, replace the app and reopen it. Test a clean download and an
upgrade with sample data and default security settings. Verify existing tasks and totals.
Fix a faulty release with a new version, update the page and cask, and avoid downgrading
an existing database.

**Homebrew.** A personal tap can live in another free public GitHub repository. Maintain the
[cask][cookbook] with a version, download URL, checksum, arm64 and minimum macOS requirements.
Once the project publishes a cask in `verrchu/homebrew-tap`, these commands could install
and update the app. They do not work today.

```sh
brew install --cask --appdir="$HOME/Applications" verrchu/tap/clockwise
brew upgrade --cask verrchu/tap/clockwise
```

The [full name][trust] grants trust to that recipe. The [destination][install] matches
the local installer. Retire a manual copy before Homebrew takes over to avoid conflicts.
A tap controls its own listings, but [Homebrew quarantines cask downloads][security].
A recipe and checksum alone cannot make an unnotarized app open normally.

- **Alacritty.** Its maintainer [declined Apple signing][choice] on 16 November 2025.
  Homebrew [disabled its cask][rule] on 1 September 2026 after a failed Gatekeeper
  check. The [listing][alacritty] still exists and is marked disabled. This affected the
  prebuilt app route. Users can still build from source.
- **Official catalog.** Apply later if demand warrants it. [Casks][criteria] must pass
  Gatekeeper, work on the latest macOS and offer a verifiable upstream build. Under the
  [current policy][policy], projects younger than 30 days are normally ineligible.
  Clockwise's repository was created on 23 December. Self-submissions normally need
  **90 forks, 90 watchers or 225 stars**. Exceptions exist. Homebrew requires a human to
  [review and disclose AI assistance][ai] before submission.

**Automatic updates.** [Sparkle][sparkle] is free to use. A direct build could use
a [signed update archive][appcast] and a feed on the free site. Protect the update key
separately. Ask before contacting the host, which can see the requester's IP address.
Keep checks optional, send no task data and let Homebrew manage its own installations.
Defer this until manual updates prove inconvenient.

## When a Store listing makes sense

Consider a Store release if search visibility and managed updates justify a separate
build. [Apple allows Apple silicon-only apps][arm]. An [individual seller's legal name][enroll]
is public. Customers [sign in to the Store][account] even for free apps. [App Review][review]
requires a sandboxed build, a privacy policy and Store-only updates. Leave Sparkle out.
Submit through App Store Connect with Store signing. The [submission process][storecheck]
already includes the security checks, so it needs no separate notarization.

The [database](../Sources/Clockwise/SessionStore.swift) lives in Application Support.
Sandboxing changes that location. Plan and test [migration into the container][migration]
and the reverse move before promising channel switching. Verify existing tasks and totals,
offline startup, the menu and the floating panels across Spaces. Keep the local build
available regardless of how the app is distributed.

**Next decision.** Are local builds sufficient for now, or is a Finder-ready download
worth the annual membership and public signing identity? The Store can wait either way.

[tap]: https://github.com/verrchu/homebrew-tap
[release]: https://github.com/verrchu/clockwise/releases/latest
[issue]: https://github.com/verrchu/clockwise/issues/131
[parent]: https://github.com/verrchu/clockwise/issues/130
[ci]: https://github.com/verrchu/clockwise/issues/132
[enroll]: https://developer.apple.com/programs/enroll/
[id]: https://developer.apple.com/help/glossary/developer-id-certificate/
[renew]: https://developer.apple.com/help/account/access/resolving-access-issues/
[gatekeeper]: https://support.apple.com/en-us/102445
[existing]: https://developer.apple.com/help/account/certificates/create-developer-id-certificates/
[free]: https://developer.apple.com/help/glossary/paid-apps-agreement/
[clt]: https://developer.apple.com/documentation/xcode/installing-the-command-line-tools
[taps]: https://docs.brew.sh/How-to-Create-and-Maintain-a-Tap
[formula]: https://docs.brew.sh/Formula-Cookbook
[core]: https://docs.brew.sh/Acceptable-Formulae
[ports]: https://www.macports.org/
[portguide]: https://guide.macports.org/
[github]: https://github.com/pricing
[releases]: https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases
[pages]: https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits
[cloudflare]: https://developers.cloudflare.com/pages/platform/limits/
[domain]: https://porkbun.com/products/domains/com
[notary]: https://developer.apple.com/documentation/security/customizing-the-notarization-workflow
[immutable]: https://docs.github.com/en/code-security/concepts/supply-chain-security/immutable-releases
[runners]: https://docs.github.com/en/actions/reference/runners/github-hosted-runners
[cookbook]: https://docs.brew.sh/Cask-Cookbook
[trust]: https://docs.brew.sh/Tap-Trust
[install]: https://docs.brew.sh/Installation
[security]: https://docs.brew.sh/Homebrew-Security-and-Supply-Chain
[choice]: https://github.com/alacritty/alacritty/issues/8749#issuecomment-3538882791
[rule]: https://github.com/Homebrew/homebrew-cask/blob/b7253f29ab6d05d9240d4ff41033acb48ddb51ed/Casks/a/alacritty.rb#L15
[alacritty]: https://formulae.brew.sh/cask/alacritty
[criteria]: https://docs.brew.sh/Acceptable-Casks
[policy]: https://docs.brew.sh/Package-Acceptance-Policy#notability
[ai]: https://docs.brew.sh/Responsible-AI-Usage
[sparkle]: https://sparkle-project.org/
[appcast]: https://sparkle-project.org/documentation/publishing/
[arm]: https://developer.apple.com/videos/play/wwdc2026/102/?id=307
[account]: https://support.apple.com/guide/app-store/sign-in-fir6253293d/mac
[review]: https://developer.apple.com/app-store/review/guidelines/
[storecheck]: https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/
[migration]: https://developer.apple.com/documentation/security/migrating-your-app-s-files-to-its-app-sandbox-container
