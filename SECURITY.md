# Security and release policy

Use [private vulnerability reporting](https://github.com/anoop2811/homebrew-tap/security/advisories/new)
for suspected compromise. Do not post credentials, tokens or private repository content.

## Installation boundary

Review the [formula](Formula/factory.rb) before trusting it.
Homebrew checks the selected binary against its SHA-256 before installation.
The formula has no post-install script or telemetry. Installing a formula
trusts Ruby from this tap. A checksum alone cannot protect against an
attacker who can replace the formula itself.

The maintainer and CI verify all four binary attestations before updates.
On a trusted checkout, use `ruby scripts/release.rb check` to repeat that
check with Ruby and an authenticated GitHub CLI. Check the Linux or macOS
target's printed digest against `shasum -a 256 "$(brew --prefix anoop2811/tap/factory)/bin/factory"`.
The verifier downloads artifacts into a temporary directory and never runs
them. Project initialization performs its own release verification.

## Publishing

The tap checks the latest upstream release hourly and repeats full verification
of the tap's pinned version daily. To check immediately after release qualification,
run **Release provenance** on `main` in the tap's Actions tab. A tag alone
cannot trigger publication. Scheduled checks can be delayed by GitHub.

1. A read-only job checks the current formula and any newer stable candidate.
   It requires successful upstream release qualification for the exact tag
   and revision, four checksums and four signed subjects. If qualification is
   still running, wait for the next check. Investigate a failure before retrying.
2. Only for a verified upgrade, a separate job with tap contents write access
   rebuilds the two files from trusted main and validated release metadata.
   It requires GitHub to confirm a signed commit before creating or reusing
   `automation/factory-vX.Y.Z`. It never updates a branch,
   opens or approves a PR, merges or changes upstream. The tap's protected
   main branch still requires a PR and the **Verify official release** check.
3. Use the link in the run summary to open the PR. Check the upstream diff,
   qualification run, four URLs, checksums and SOURCE_REVISION. The PR check
   reads GitHub's proposed merge as data with the base verifier. Test the
   installation in isolation before a maintainer squash-merges. This is
   a single-maintainer review gate.
4. An existing branch with different contents or a stale base stops automation.
   Inspect it before closing a stale PR and removing the branch. Never replace
   a checksum for an existing tag. Investigate changed bytes or moved tags.

Manual recovery from a clean branch off main remains available with
`ruby scripts/release.rb update`. Submit only the formula and SOURCE_REVISION.
Review changes to verification policy separately.

## Credentials

Keep long-lived maintainer credentials in 1Password. Use the
[1Password GitHub CLI integration](https://developer.1password.com/docs/cli/shell-plugins/github/)
for local authentication. Do not add a token to this repository, a Git remote,
a formula, a release asset or a repository secret. CI uses short-lived GitHub
Actions tokens. Only the branch creation job has tap contents write access.
Consumers use their own GitHub CLI login for authenticated project setup.
Homebrew installation is public.

## Formula name

Homebrew maps the former `software-ai-factory` name to `factory`. Use
`anoop2811/tap/factory` to identify this tap explicitly. There is also an
unrelated Factory.app cask. The rename keeps the original release hashes
and the executable name.
