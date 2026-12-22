# frozen_string_literal: true

# Run only from a trusted tap checkout. Never load or execute proposed Ruby.
require "digest"
require "json"
require "open3"
require "tmpdir"

REPO = "anoop2811/software-factory-template"
TAP = "anoop2811/homebrew-tap"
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

def current_tag(original)
  original[%r{/download/(#{TAG})/}, 1] || abort("Missing current release")
end

def tap_api(path, body = nil)
  args = ["gh", "api", "repos/#{TAP}/#{path}"]
  return JSON.parse(run(*args)) unless body

  output, status = Open3.capture2(*args, "--method", "POST", "--input", "-", stdin_data: JSON.generate(body))
  abort "Cannot create #{path}" unless status.success?
  JSON.parse(output)
end

# Run on a fresh checkout. No artifact, patch, branch content or command crosses
# the job boundary. The only writable ref this code requests is a new version branch.
def stage(proposal)
  base = ENV.fetch("GITHUB_SHA")
  abort "Expected a trusted tap run" unless ENV["GITHUB_REPOSITORY"] == TAP &&
    ENV["GITHUB_REF"] == "refs/heads/main" && %w[schedule workflow_dispatch].include?(ENV["GITHUB_EVENT_NAME"]) &&
    run("git", "rev-parse", "HEAD").strip == base
  tag, revision, digests = proposal.values_at("tag", "revision", "digests")
  abort "Invalid release metadata" unless tag.is_a?(String) && /\A#{TAG}\z/.match?(tag) &&
    revision.is_a?(String) && /\A[a-f0-9]{40}\z/.match?(revision) &&
    digests.is_a?(Hash) && digests.keys.sort == TARGETS.sort &&
    digests.values.all? { |d| d.is_a?(String) && /\A[a-f0-9]{64}\z/.match?(d) }

  original = File.binread(SHORT_FORMULA)
  old_tag = current_tag(original)
  abort "Expected a new release and revision" unless Gem::Version.new(tag[1..]) > Gem::Version.new(old_tag[1..]) &&
    revision != File.read("SOURCE_REVISION").strip
  abort "Tap main advanced" unless tap_api("git/ref/heads/main").dig("object", "sha") == base
  abort "Upstream changed" unless api("releases/latest").values_at("tag_name", "draft", "prerelease") == [tag, false, false] &&
    api("commits/refs/tags/#{tag}").fetch("sha") == revision

  files = {SHORT_FORMULA => render(original, old_tag, tag, digests), "SOURCE_REVISION" => "#{revision}\n"}
  entries = files.map { |path, content| {path: path, mode: "100644", type: "blob", content: content} }
  tree = tap_api("git/trees", base_tree: run("git", "rev-parse", "HEAD^{tree}").strip, tree: entries).fetch("sha")
  branch = "automation/factory-#{tag}"
  ref = "refs/heads/#{branch}"
  existing = tap_api("git/matching-refs/heads/#{branch}").find { |r| r["ref"] == ref }
  if existing
    commit = tap_api("git/commits/#{existing.fetch("object").fetch("sha")}")
    abort "Existing proposal differs. Inspect #{branch}." unless commit.dig("tree", "sha") == tree &&
      commit.fetch("parents").map { |p| p.fetch("sha") } == [base]
  else
    commit = tap_api("git/commits", message: "factory: update to #{tag}", tree: tree, parents: [base])
  end
  abort "Expected a signed proposal commit" unless commit.dig("verification", "verified") == true
  tap_api("git/refs", ref: ref, sha: commit.fetch("sha")) unless existing
  link = "https://github.com/#{TAP}/compare/main...#{branch}?expand=1"
  File.open(ENV.fetch("GITHUB_STEP_SUMMARY"), "a") { |f| f.puts "[Review factory #{tag} and open a pull request](#{link})" }
end

def release_run(tag, revision)
  runs = api("actions/workflows/#{WORKFLOW}/runs?branch=#{tag}&event=release").fetch("workflow_runs")
  runs.select do |r|
    r["event"] == "release" && r["head_branch"] == tag && r["head_sha"] == revision
  end.max_by { |r| r.fetch("run_number") }
end

def verify(mode)
  original = File.binread(FORMULA)
  old_tag = current_tag(original)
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
        modes = run("git", "ls-tree", "FETCH_HEAD", "--", FORMULA, "SOURCE_REVISION").lines
        abort "Expected regular release files" unless modes.size == 2 && modes.all? { |line| line.start_with?("100644 blob ") }
      end
    end
  end
  tag = proposed[%r{/download/(#{TAG})/}, 1] or abort "Invalid proposed version"
  if %w[update prepare].include?(mode) || tag != old_tag
    latest = api("releases/latest").fetch("tag_name")
    abort "Unexpected release tag" unless /\A#{TAG}\z/.match?(latest)
    abort "Only the latest stable release may replace an existing version" if mode == "pr" && tag != latest
    if mode == "prepare"
      if latest == old_tag && ENV["LIGHTWEIGHT"] == "true"
        puts "No newer stable release than #{old_tag}."
        return
      end
      # Do not let an upgrade hide a moved tag or changed bytes in the current release.
      verify("check") if latest != old_tag
    end
    tag = latest
  end
  abort "Refusing a downgrade" if Gem::Version.new(tag.delete_prefix("v")) < Gem::Version.new(old_tag.delete_prefix("v"))
  release = api("releases/tags/#{tag}")
  abort "Expected a published stable release" unless release.values_at("tag_name", "draft", "prerelease") == [tag, false, false]
  revision = api("commits/refs/tags/#{tag}").fetch("sha")
  abort "Bad release revision" unless /\A[a-f0-9]{40}\z/.match?(revision)
  abort "Release tag moved" if tag == old_tag && revision != old_revision
  qualification = release_run(tag, revision)
  if mode == "prepare" && tag != old_tag && %w[requested waiting pending queued in_progress].include?(qualification&.fetch("status"))
    puts "Waiting for #{tag} release qualification. The next check will retry."
    return
  end
  abort "Missing successful release qualification" unless qualification&.values_at("status", "conclusion") == ["completed", "success"]
  digests = verify_assets(tag, revision)
  expected = render(original, old_tag, tag, digests)
  abort "Published bytes changed for #{tag}" if tag == old_tag && expected != original
  if mode == "prepare" && tag != old_tag
    abort "Expected a different release revision" if revision == old_revision
    proposal = JSON.generate(tag: tag, revision: revision, digests: digests)
    File.open(ENV.fetch("GITHUB_OUTPUT"), "a") { |f| f.puts "proposal=#{proposal}" }
  elsif mode == "update" && tag != old_tag
    File.binwrite(FORMULA, expected)
    File.write("SOURCE_REVISION", "#{revision}\n")
    puts "Review the diff and submit a pull request for #{tag}."
  else
    abort "Upstream release changed. Review it before running ruby scripts/release.rb update" if mode == "watch" && api("releases/latest").fetch("tag_name") != tag
    abort "Unexpected formula or source change" unless proposed.b == expected.b && revision_file == "#{revision}\n"
    puts "All four #{tag} artifacts match #{revision}."
  end
end

if $PROGRAM_NAME == __FILE__
  mode = ARGV.shift || "check"
  abort "Usage: ruby scripts/release.rb [check|watch|update|pr|prepare|stage]" unless ARGV.empty? &&
    %w[check watch update pr prepare stage].include?(mode)
  mode == "stage" ? stage(JSON.parse(ENV.fetch("PROPOSAL"))) : verify(mode)
end
