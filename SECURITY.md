# Security and release policy

Use [private vulnerability reporting](https://github.com/anoop2811/homebrew-tap/security/advisories/new)
for suspected compromise. Do not post credentials, tokens or private repository content.

## Installation boundary

Review the [formula](Formula/software-ai-factory.rb) before trusting it.
Homebrew checks the selected binary against its SHA-256 before installation.
The formula has no post-install script or telemetry. Installing a formula
trusts Ruby from this tap. A checksum alone cannot protect against an
attacker who can replace the formula itself.

The maintainer and CI verify all four binary attestations before updates.
On a trusted checkout, use `ruby scripts/release.rb check` to repeat that
check with Ruby and an authenticated GitHub CLI. Check the Linux or macOS
target's printed digest against `shasum -a 256 "$(brew --prefix software-ai-factory)/bin/factory"`.
The verifier downloads artifacts into a temporary directory and never runs
them. Project initialization performs its own release verification.

## Publishing

1. The read-only daily check flags a newer stable release or a mismatch.
   Check the upstream diff and the successful release qualification run.
2. On a clean branch from main run `ruby scripts/release.rb update`.
   Review the four URLs, hashes and SOURCE_REVISION. Never replace a checksum
   for an existing tag. A moved tag or a changed binary needs investigation.
3. Submit only the formula and SOURCE_REVISION in the release PR. The PR
   check reads the merge as data using the base verifier. Changes to the
   verification process require separate review. Check the workflow diff
   and the run's identity before merging. Test installation in isolation.
4. The maintainer reviews and squash-merges the PR. The tap has one
   maintainer. This is a manual publication gate, not independent two-person
   approval. The update job has no push or PR creation step.

## Credentials

Keep long-lived maintainer credentials in 1Password. Use the
[1Password GitHub CLI integration](https://developer.1password.com/docs/cli/shell-plugins/github/)
for local authentication. Do not add a token to this repository, a Git remote,
a formula, a release asset or a repository secret. Release checks use only the
short-lived read-only GitHub Actions token. Consumers use their own GitHub CLI
login for authenticated project setup. Homebrew installation is public.

## Shorter formula name

The planned move to `anoop2811/tap/factory` requires a separate PR.
The base verifier permits only a change of Ruby class and filename, the
exact Homebrew rename mapping and documentation updates. No release,
checksum, dependency or executable change belongs in that PR. Use the
qualified name to distinguish this CLI from the unrelated Factory.app cask.
