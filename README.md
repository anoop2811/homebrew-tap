# Homebrew tap for Software AI Factory

Install the [Software AI Factory CLI](https://softwareaifactory.sh/) on macOS
or Linux, on Apple Silicon, Intel/AMD x86-64 or Linux ARM64.

```sh
brew install anoop2811/tap/factory
factory help
```

If Homebrew asks for trust, review the [formula](Formula/factory.rb)
and approve only `anoop2811/tap/factory`.

Use the full install command. Bare `brew install factory` can select the
[unrelated Factory.app cask](https://formulae.brew.sh/cask/factory). Once
installed, the command is simply `factory`.

## Set up a project

Check `gh auth status` first. Run `gh auth login` if needed. From the root
of a project you want to initialize, run one of the following commands.

```sh
factory init --pack go
# Or select both packs
factory init --pack go,typescript
```

The initializer asks for settings and confirmation before installing project
files. It can install project dependencies. Use `./factory doctor` inside the
initialized project. The precompiled CLI needs no Go compiler. Your project's
checks may require Go, Node.js or other tools.

## Update the CLI and projects separately

```sh
brew update
brew upgrade anoop2811/tap/factory
brew list --versions --formula factory
```

Already installed as `software-ai-factory`? Homebrew's rename map connects
the old name to `factory`. If Homebrew requests trust for the new name,
inspect the formula and use `brew trust --formula anoop2811/tap/factory`.
If the old name still appears after `brew update`, run
`brew migrate --formula anoop2811/tap/factory` to relink the installed CLI.

Homebrew updates the global `factory` command. Existing projects keep their
own `./factory` runtime. To review a project upgrade, run the global command
at the installation root and select a published version explicitly.

```sh
factory upgrade --ref v0.3.0 --dry-run --json
```

Read the [upgrade guide](https://github.com/anoop2811/software-factory-template/blob/main/docs/UPGRADING.md)
before applying a proposal. Removing the Homebrew package leaves project files intact.

## Distribution decision

The tap follows the upstream GitHub owner. Match the formula name to the
`factory` command, install only the matching prebuilt release binary and
depend on GitHub CLI for authenticated project setup. Keep the checksum
in the formula. Never run project initialization or upgrade during a brew
install, test or update.

Use the four bootstrap artifacts produced by the
[release workflow](https://github.com/anoop2811/software-factory-template/blob/v0.3.0/.github/workflows/runtime-release.yml#L34-L47).
Require a successful release workflow, verify GitHub provenance and match
all four checksums before publishing a stable version. Skip prereleases and
refuse downgrades. The updater runs in this tap with no upstream write access.

See [release verification and maintenance](SECURITY.md) for provenance
checks, update instructions and reporting concerns. The tap checks hourly and prepares
a branch for qualified stable releases. A maintainer opens the PR from the
Actions summary and reviews it before publishing. No model provider is involved.
