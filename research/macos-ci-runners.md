# macOS runners for Clockwise PRs

29 December 2026 · [#184][issue] under [#132][ci] · USD before tax

**Keep [local checks][policy] for now.** Namespace is the first provider worth testing if we
resume hosted checks. It accepts a personal repository and offers a close match for $0.45 per
five-minute job. Its GitHub App needs repository administration rights. We have no measurements
of its queue or pixel accuracy. No new services were enabled or benchmarked.

## Where the time went

In a [successful GitHub run][good], the Mac job waited 5m03s from creation to start, then took
2m27s. Checkout took 6s, formatting 12s and SwiftPM 2m02s including resolution, build and tests.
The remaining 7s covered setup and cleanup. The job timestamps cannot separate provisioning from
queueing or distinguish builds with warm caches. The Mac jobs for [#182][year] and [#183][rename]
recorded **no steps** before cancellation after 12m18s and 8m54s respectively.

Both commits still showed `Stopwatch PR checks` pending. The [workflow][workflow] skips its
status writer on cancellation. Consider a separate trusted handler that reports cancellation
as an error only if the status still belongs to that run and SHA. Never run PR code there.

## Which routes work with personal ownership?

- **Local and [standard GitHub-hosted][billing].** No extra account, app or compute fee.
  Local worktrees share one Mac. GitHub offers [five concurrent Mac jobs][limits] on Free or Pro,
  subject to queues. Its fresh [arm64 image][image] for `xcode-27` listed Xcode 27.3 (27C47)
  and SDK 27.3 on **macOS 27.0.1**. The host OS can change. Larger runners cost extra.
- **[Blacksmith][black].** Requires an organization-owned repository. Paying as an individual
  cannot change GitHub App eligibility. Using its [M4][blackprice] at $0.08/min with macOS 27
  would require a transfer, so exclude it even if credits are available.
- **Namespace.** Supports [personal installations][app] and [public repos][public]. The Runners
  app requests Actions and Administration read/write and metadata read for repo-level runners.
  Limit installation to Clockwise. It also lists runner management access for organizations.
  [M4 Pro or M5 Max][mac] machines offer a graphical desktop via VNC. The [image feed][feed]
  recorded Xcode 27.3 (27C47) on 18 December and macOS 27.3.1 on 23 December for `goldengate`.
  Select the 27.x OS and Xcode 27.3.x families, then verify the actual patch and Xcode path.
  The selectors leave patch versions free to change.
  The vendor's [11s estimate][boot] covered boot on older images. Confirm region and capacity.
  We found no guaranteed queue time on Developer.
- **Dedicated Mac.** A repository admin can [register a runner][self] on a spare M-series Mac,
  [MacStadium][stadium] hardware or EC2 without a provider GitHub App or transfer. Pay the host
  separately. MacStadium offers monthly card billing. Confirm individual signup, region and
  image before ordering. AWS requires host quota and capacity in the selected zone. Assume one
  job at a time per warm host. We maintain the desktop, toolchain and clean image ourselves.

## Example costs

Assume five billable minutes per job, no cache or credits and 730 hours for a full rental month.

| Compute | One job alone | 10 jobs/month | 50 | 200 |
| --- | ---: | ---: | ---: | ---: |
| Existing Mac or standard public GitHub | $0 extra | $0 | $0 | $0 |
| Namespace Developer, 6 vCPU and 14 GB | $0.45 | $4.50 | $22.50 | $90 |
| MacStadium M4 mini, 16 GB and 256 GB SSD | $149 | $149 | $149 | $149 |
| EC2 M1, N. Virginia, host only | $15.60 minimum | $474.50 | $474.50 | $474.50 |

[Developer][price] has a $0 base. Budget at the listed $0.09/min overage rate and confirm
the actual rate before enabling billing. Minimum one minute, then a 15s grace period before
rounding up each minute. Its 12 Mac vCPUs fit two such jobs, each limited to three hours.
The 30-day trial and [open-source sponsorship][oss] do not guarantee ongoing free Mac minutes.
Optional cache volumes cost $0.0048/GB-day plus $0.002/GB-hour for snapshots. Leave them off.
GitHub charges no self-hosted compute fee. Owned Macs use power. Rentals keep billing when idle.

### A Mac in our own VPC

[EC2 Mac][aws] runs one bare-metal Mac per Dedicated Host. [On-demand rates][rates] for
`mac2.metal` were $0.65/h in N. Virginia or $0.716/h in Ireland. [AWS bills][faq] per second
with a 24-hour minimum under Apple's licensing terms. A cold AWS image takes about 6–20 minutes
to boot. Stopping or terminating triggers scrubbing. Release the host explicitly when eligible.
Check [AMI compatibility][ami] for macOS 27 on Apple silicon. Verify the patch, bake Xcode 27.3
and a GUI session into a private image, and pin the image ID. Budget for patching and rebuilds.

For a private subnet, add encrypted [EBS][ebs] (e.g. 200 GB at $0.08/GB-month adds $16),
snapshots and [outbound networking][vpc]. At AWS's example NAT rate of $0.045/h plus $0.045/GB,
one gateway adds $32.85/month before traffic, public IPv4 and applicable data transfer charges.
A Linux VM can report status and check text. The [window tests][window] require AppKit.
[Apple’s Mac App Store licence][apple] §2B(iii) permits up to two extra development or test
VMs per qualifying Apple computer already running macOS. Check the licence for a rented host.

## Conditions for any pilot

1. **Keep the public repository isolated.** [GitHub strongly advises against self-hosting][safe]
   on public repos. Never expose a daily-use Mac. Only admit trusted same-repo SHAs via manual
   dispatch. Exclude forks and check every workflow that could target the runner. Require a clean
   VM destroyed per job, including for managed runners. [Single-job registration][runner]
   leaves disks intact. Restrict outbound HTTPS to GitHub and required package sources, deny
   inbound access and block access to private services and cloud credentials. No signing keys,
   shared writable caches or secrets. Keep checkout read-only and status writes on isolated Linux.
2. **Verify the environment.** Require arm64, full Xcode 27.3, a working AppKit window session
   and all four [exact 1× snapshots][visual] against the macOS 27.3.1 references. Record the OS,
   Xcode build and scale. Do not relax comparisons or replace references for a runner. Treat
   [GitHub logs][logs] (90 days by default) as public. Keep only the four synthetic comparison
   sets for one day on failure. Check [provider log][providerlogs] access and retention first.
3. **Measure only after approval.** Open a separate operator issue before any setup or spend.
   Try ten Namespace jobs including two simultaneous PRs. Compare cold and warm runs. Record
   queue, VM startup, package fetch, compile, tests and billed minutes separately where available.
   Aim for at least 9/10 starting within 60s and finishing within 5 minutes, ten exact passes and
   at most $5 total. Keep the 20-minute execution limit and monitor [queue time][limits]
   separately (up to 24 hours self-hosted). Stop if access, isolation or cost limits fail.
4. **Preserve review.** Keep the documentation-only skip and run the same formatter and full
   Swift suite on the exact PR head. A new SHA needs fresh checks and independent review.
   If a pilot fails, remove the runner profile and app access, restore `xcode-27` in the manual
   workflow and keep checks local until the owner resumes hosted runs.

[issue]: https://github.com/verrchu/clockwise/issues/184
[ci]: https://github.com/verrchu/clockwise/issues/132
[policy]: ../GUIDELINES.md#manual-pr-checks
[good]: https://github.com/verrchu/clockwise/actions/runs/52147996831
[year]: https://github.com/verrchu/clockwise/actions/runs/52591250486
[rename]: https://github.com/verrchu/clockwise/actions/runs/52591867528
[workflow]: ../.github/workflows/pr-checks.yml
[billing]: https://docs.github.com/en/billing/concepts/product-billing/github-actions
[limits]: https://docs.github.com/en/actions/reference/limits
[image]: https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md
[black]: https://docs.blacksmith.sh/introduction/quickstart
[blackprice]: https://www.blacksmith.sh/pricing
[app]: https://namespace.so/docs/solutions/github-actions
[public]: https://namespace.so/blog/completing-the-circle-with-github-runners
[mac]: https://namespace.so/docs/architecture/compute/macos
[feed]: https://global.namespaceapis.com/feed/images/githubrunner.rss
[boot]: https://namespace.so/blog/changelog-012
[self]: https://docs.github.com/en/actions/concepts/runners/self-hosted-runners
[stadium]: https://macstadium.com/pricing
[price]: https://namespace.so/pricing
[oss]: https://namespace.so/opensource
[aws]: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/ec2-mac-instances.html
[rates]: https://aws.amazon.com/ec2/dedicated-hosts/pricing/
[faq]: https://aws.amazon.com/ec2/instance-types/mac/faqs/
[ami]: https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/macos-ami-overview.html
[ebs]: https://aws.amazon.com/ebs/pricing/
[vpc]: https://aws.amazon.com/vpc/pricing/
[window]: ../Tests/StopwatchTests/CalendarYearDaysTests.swift
[apple]: https://www.apple.com/legal/sla/docs/macOS27.pdf
[safe]: https://docs.github.com/en/actions/reference/security/secure-use#hardening-for-self-hosted-runners
[runner]: https://docs.github.com/en/actions/reference/runners/self-hosted-runners
[visual]: ../GUIDELINES.md#visual-regression-tests
[logs]: https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/managing-github-actions-settings-for-a-repository
[providerlogs]: https://namespace.so/docs/solutions/github-actions/debugging/logging
