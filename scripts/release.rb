# frozen_string_literal: true

# Run only from a trusted tap checkout. Never load or execute proposed Ruby.
require "digest"
require "json"
require "open3"
require "tmpdir"

REPO = "anoop2811/software-factory-template"
LEGACY_FORMULA = "Formula/software-ai-factory.rb"
SHORT_FORMULA = "Formula/factory.rb"
FORMULA = File.file?(SHORT_FORMULA) ? SHORT_FORMULA : LEGACY_FORMULA
TARGETS = %w[darwin-arm64 darwin-amd64 linux-arm64 linux-amd64].freeze
TAG = /v(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)/
WORKFLOW = "runtime-release.yml"

def run(*args)
  output, status = Open3.capture2(*args)
  abort "#{args.first} command failed" unless status.success?
  output
end

def api(path)
  JSON.parse(run("gh", "api", "repos/#{REPO}/#{path}"))
end

def verify_assets(tag, revision)
  Dir.mktmpdir do |dir|
    Dir.chdir(dir) do
      run("gh", "release", "download", tag, "--repo", REPO, "--pattern", "factory-bootstrap-*",
          "--pattern", "runtime-attestations.jsonl", "--pattern", "SHA256SUMS")
      File.write("roots.jsonl", run("gh", "attestation", "trusted-root"))
      sums = File.readlines("SHA256SUMS", chomp: true)
      TARGETS.to_h do |target|
        file = "factory-bootstrap-#{tag}-#{target}"
        digest = Digest::SHA256.file(file).hexdigest
        abort "Invalid checksum for #{file}" unless sums.count("#{digest}  ./#{file}") == 1
        result = run("gh", "attestation", "verify", file, "--repo", REPO,
                     "--signer-workflow", "#{REPO}/.github/workflows/#{WORKFLOW}",
                     "--source-digest", revision, "--source-ref", "refs/tags/#{tag}",
                     "--bundle", "runtime-attestations.jsonl", "--custom-trusted-root", "roots.jsonl",
                     "--deny-self-hosted-runners", "--format", "json")
        valid = JSON.parse(result).any? do |r|
          r.dig("verificationResult", "statement", "subject").any? do |subject|
            subject["name"] == file && subject.dig("digest", "sha256") == digest
          end
        end
        abort "Missing signed subject for #{file}" unless valid
        puts "#{file} #{digest}"
        [target, digest]
      end
    end
  end
end

def render(original, old_tag, tag, digests)
  updated = original.gsub("/#{old_tag}/factory-bootstrap-#{old_tag}-", "/#{tag}/factory-bootstrap-#{tag}-")
  digests.each do |target, digest|
    match = /(factory-bootstrap-#{Regexp.escape(tag)}-#{target}", using: :nounzip\n      sha256 ")[a-f0-9]{64}"/
    abort "Unexpected formula layout for #{target}" unless updated.scan(match).size == 1
    updated.sub!(match) { "#{$1}#{digest}\"" }
  end
  updated
end

# This transition is available only while the trusted base still uses the long name.
# Keep the ordinary release comparison against the original, attested formula.
def verify_rename(paths, original)
  files = [LEGACY_FORMULA, SHORT_FORMULA, "formula_renames.json"]
  abort "Keep the rename separate" unless (paths - %w[README.md SECURITY.md]).sort == files.sort
  tree = run("git", "ls-tree", "FETCH_HEAD", "--", *files).lines.map do |entry|
    mode, type, _, name = entry.split
    abort "Expected regular files" unless mode == "100644" && type == "blob"
    name
  end
  abort "Expected a single renamed formula and mapping" unless tree.sort == [SHORT_FORMULA, "formula_renames.json"]
  mapping = JSON.pretty_generate("software-ai-factory" => "factory") + "\n"
  abort "Unexpected rename mapping" unless run("git", "show", "FETCH_HEAD:formula_renames.json") == mapping
  renamed = original.sub(/\Aclass SoftwareAiFactory < Formula\n/, "class Factory < Formula\n")
  abort "Unexpected formula edit" unless run("git", "show", "FETCH_HEAD:#{SHORT_FORMULA}").b == renamed.b
end

def verify
  mode = ARGV.shift || "check"
  abort "Usage: ruby scripts/release.rb [check|watch|update|pr]" unless ARGV.empty? && %w[check watch update pr].include?(mode)
  original = File.binread(FORMULA)
  old_tag = original[%r{/download/(#{TAG})/}, 1] or abort "Missing current release"
  old_revision = File.read("SOURCE_REVISION").strip
  proposed = original
  revision_file = "#{old_revision}\n"
  if mode == "pr"
    # The workflow fetches GitHub's merge commit as a Git object only.
    paths = run("git", "diff", "--no-renames", "--name-only", "-z", "HEAD", "FETCH_HEAD").split("\0")
    if FORMULA == LEGACY_FORMULA && paths.include?(SHORT_FORMULA)
      verify_rename(paths, original)
    else
      proposed = run("git", "show", "FETCH_HEAD:#{FORMULA}")
      revision_file = run("git", "show", "FETCH_HEAD:SOURCE_REVISION")
      paths.each do |path|
        next if [FORMULA, "SOURCE_REVISION"].include?(path)
        next if %w[LICENSE README.md SECURITY.md scripts/release.rb .github/workflows/provenance.yml].include?(path)
        abort "Unrecognized tap file. Review the verifier policy first."
      end
      if paths.include?(FORMULA) || paths.include?("SOURCE_REVISION")
        abort "Keep release updates separate" unless paths.sort == [FORMULA, "SOURCE_REVISION"]
      end
    end
  end
  tag = proposed[%r{/download/(#{TAG})/}, 1] or abort "Invalid proposed version"
  if mode == "update" || tag != old_tag
    latest = api("releases/latest").fetch("tag_name")
    abort "Unexpected release tag" unless /\A#{TAG}\z/.match?(latest)
    abort "Only the latest stable release may replace an existing version" if mode == "pr" && tag != latest
    tag = latest
  end
  abort "Refusing a downgrade" if Gem::Version.new(tag.delete_prefix("v")) < Gem::Version.new(old_tag.delete_prefix("v"))
  release = api("releases/tags/#{tag}")
  abort "Expected a published stable release" unless release.values_at("tag_name", "draft", "prerelease") == [tag, false, false]
  revision = api("commits/refs/tags/#{tag}").fetch("sha")
  abort "Bad release revision" unless /\A[a-f0-9]{40}\z/.match?(revision)
  abort "Release tag moved" if tag == old_tag && revision != old_revision
  runs = api("actions/workflows/#{WORKFLOW}/runs?branch=#{tag}&event=release&status=success").fetch("workflow_runs")
  abort "Missing successful release qualification" unless runs.any? { |r| r["head_sha"] == revision && r["head_branch"] == tag }
  expected = render(original, old_tag, tag, verify_assets(tag, revision))
  abort "Published bytes changed for #{tag}" if tag == old_tag && expected != original
  if mode == "update" && tag != old_tag
    File.binwrite(FORMULA, expected)
    File.write("SOURCE_REVISION", "#{revision}\n")
    puts "Review the diff and submit a pull request for #{tag}."
  else
    abort "Upstream release changed. Review it before running ruby scripts/release.rb update" if mode == "watch" && api("releases/latest").fetch("tag_name") != tag
    abort "Unexpected formula or source change" unless proposed.b == expected.b && revision_file == "#{revision}\n"
    puts "All four #{tag} artifacts match #{revision}."
  end
end

verify if $PROGRAM_NAME == __FILE__
