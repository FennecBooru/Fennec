# frozen_string_literal: true

require("net/http")
require("json")

class GitHelper
  include(Singleton)

  REVISION_FILE = Rails.root.join("REVISION")

  attr_accessor(:enabled, :upstream_enabled, :git_exists, :repo_exists, :origin, :upstream, :local)
  alias enabled? enabled
  alias upstream_enabled? upstream_enabled
  alias repo_exists? repo_exists

  def self.revision_file_commit
    File.read(REVISION_FILE).strip.presence if File.exist?(REVISION_FILE)
  end

  def initialize
    @enabled = false
    @git_exists = system("type git > /dev/null 2>&1")
    unless @git_exists
      Rails.logger.error("git is not installed")
      load_from_revision_file
      return
    end
    @repo_exists = system("git rev-parse --show-toplevel > /dev/null 2>&1")
    unless @repo_exists
      Rails.logger.error("not in a git repo")
      load_from_revision_file
      return
    end

    @enabled = true
    @local = LocalRef.new
    if Rails.env.production?
      fallback_commit = self.class.revision_file_commit || @local.commit
      begin
        @origin = Ref.new("internal", "master", Fennec.config.local_source_code_url)
      rescue StandardError => e
        Rails.logger.warn("git: #{e.message}, falling back to revision file for origin")
        @origin = RevisionRef.new(fallback_commit, Fennec.config.local_source_code_url)
      end
      begin
        @upstream = Ref.new("upstream", "master", Fennec.config.source_code_url)
      rescue StandardError => e
        Rails.logger.warn("git: #{e.message}, using remote comparison for upstream")
        @upstream = RevisionRef.new(nil, Fennec.config.source_code_url, branch: "master")
      end
    else
      branch = `git rev-parse --abbrev-ref HEAD`.strip
      remote = `git config branch.#{branch}.remote`.strip
      begin
        @origin = Ref.new(remote, branch, Fennec.config.source_code_url)
      rescue StandardError => e
        # local branches that haven't been pushed
        Rails.logger.warn("git: #{e.message}, using the local commit for origin")
        @origin = RevisionRef.new(@local.commit, Fennec.config.source_code_url, branch: branch)
      end
      @upstream = nil
    end
  end

  class Ref
    attr_accessor(:remote, :branch, :url, :exists, :commit, :tag)

    def initialize(remote, branch, url)
      @remote = remote
      @branch = branch
      @url = url

      @exists = system("git show-ref --quiet #{remote}/#{branch}")
      raise(StandardError, "#{remote}/#{branch} does not exist") unless @exists
      return unless @exists
      @commit = `git rev-parse #{remote}/#{branch}`.strip
      raise("Could not get commit for #{remote}/#{branch}") if @commit.blank?
      @tag = `git tag --points-at #{commit}`.strip.presence
    end

    def short_commit
      @commit&.[](0..7)
    end

    def latest
      return @latest if instance_variable_defined?(:@latest)
      system("git fetch #{remote} #{branch}")
      @latest = `git rev-parse #{remote}/#{branch}`.strip.presence
    end

    def reset_latest
      remove_instance_variable(:@latest)
    end

    def commit_url(commit)
      "#{url}/commit/#{commit}"
    end

    def tag_url(tag)
      "#{url}/releases/tag/#{tag}"
    end

    def latest_commit_url
      commit_url(latest)
    end

    def current_commit_url
      commit_url(commit)
    end

    def current_tag_url
      tag.present? ? tag_url(tag) : nil
    end

    def compare(ref)
      Comparison.new(self, ref)
    end
    alias diff compare

    def ==(other)
      other.is_a?(Ref) && remote == other.remote && branch == other.branch
    end
  end

  # Used when .git is absent but a REVISION file was baked into the image.
  # Also used to represent a remote branch head (commit: nil, branch: "master")
  # for remote comparisons via the GitHub API.
  class RevisionRef
    attr_reader(:remote, :branch, :url, :commit, :tag, :exists)

    def initialize(commit, url, branch: nil)
      @remote = nil
      @branch = branch
      @url = url
      @commit = commit
      @tag = nil
      @exists = true
    end

    def short_commit
      @commit&.[](0..7)
    end

    def latest
      @commit
    end

    def reset_latest
      nil
    end

    def commit_url(sha)
      "#{@url}/commit/#{sha}" if @url
    end

    def tag_url(_tag)
      nil
    end

    def latest_commit_url
      nil
    end

    def current_commit_url
      commit_url(@commit)
    end

    def current_tag_url
      nil
    end

    def compare(ref)
      RemoteComparison.new(self, ref)
    end
    alias diff compare

    def ==(other)
      other.is_a?(RevisionRef) && @commit == other.commit && @branch == other.branch
    end
  end

  class LocalRef < Ref
    def initialize
      @remote = nil
      @branch = nil
      @url = nil
      @exists = true
      @commit = `git rev-parse HEAD`.strip.presence || GitHelper.revision_file_commit
      @tag = @commit ? `git tag --points-at #{@commit}`.strip.presence : nil
    end

    alias latest commit

    def noop(*)
      nil
    end

    alias commit_url noop
    alias tag_url noop
    alias latest_commit_url noop
    alias current_commit_url noop
    alias current_tag_url noop

    def compare(ref)
      ref.is_a?(RevisionRef) ? RemoteComparison.new(self, ref) : Comparison.new(self, ref)
    end
    alias diff compare
  end

  class Comparison
    attr_accessor(:a, :b)

    def initialize(a, b)
      @a = a
      @b = b
    end

    def common
      @common ||= `git merge-base #{a.commit} #{b.commit}`.strip
    end

    def behind
      @behind ||= `git rev-list --count #{a.commit}..#{b.commit}`.strip.to_i
    end

    def behind?
      behind > 0
    end

    def ahead
      @ahead ||= `git rev-list --count #{b.commit}..#{a.commit}`.strip.to_i
    end

    def ahead?
      ahead > 0
    end

    def ==(other)
      other.is_a?(Comparison) && a == other.a && b == other.b
    end
  end

  # Compares two refs using the GitHub compare API — used when git commands are
  # unavailable (built container) or when comparing against a RevisionRef.
  # `a` must have a commit; `b` must have a branch or commit and a url.
  class RemoteComparison
    attr_reader(:a, :b)

    def initialize(a, b)
      @a = a
      @b = b
    end

    def behind
      data[:behind]
    end

    def behind?
      behind > 0
    end

    def ahead
      data[:ahead]
    end

    def ahead?
      ahead > 0
    end

    def common
      data[:common]
    end

    # false when a isn't in the repo, or it couldn't be checked
    def found?
      data[:found] || false
    end

    def ==(other)
      other.is_a?(RemoteComparison) && a == other.a && b == other.b
    end

    private

    # every page's footer links the common commit, so this is shared between workers instead of asking github each time
    def data
      @data ||= Cache.fetch("git_remote_comparison:#{@a.commit}:#{@b.branch || @b.commit}:#{@a.url || @b.url}", expires_in: 1.hour) { fetch }
    end

    def fetch
      base = @a.commit
      head = @b.branch || @b.commit
      url  = @a.url || @b.url

      return defaults unless base && head && url

      match = url.match(%r{github\.com/([^/]+/[^/]+?)(?:\.git)?/?$})
      return defaults unless match

      repo = match[1]
      uri  = URI("https://api.github.com/repos/#{repo}/compare/#{base}...#{head}")

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 5) do |http|
        req = Net::HTTP::Get.new(uri)
        req["Accept"]     = "application/vnd.github+json"
        req["User-Agent"] = Fennec.config.user_agent
        http.request(req)
      end

      return defaults unless response.is_a?(Net::HTTPSuccess)

      parsed = JSON.parse(response.body)
      {
        found:  true,
        behind: parsed["behind_by"].to_i,
        ahead:  parsed["ahead_by"].to_i,
        common: parsed.dig("merge_base_commit", "sha") || base,
      }
    rescue StandardError => e
      Rails.logger.warn("git: remote comparison failed: #{e.message}")
      defaults
    end

    def defaults
      { behind: 0, ahead: 0, common: @a.commit }
    end
  end

  def public_ref
    return upstream if upstream.present? && upstream.commit.present?
    origin
  end

  # Where the deployed code meets the public repo. Only an internal repo that's separate from the public one needs a
  # comparison, otherwise the deployed commit is already public
  def common_commit
    internal_repo? ? public_comparison.common : origin.commit
  end

  def internal_repo?
    upstream.present? && origin.url.present? && origin.url != upstream.url
  end

  # kept so the comparison isn't redone on every page
  def public_comparison
    @public_comparison ||= origin.compare(upstream)
  end

  def commit_url(commit)
    "#{origin.url}/commit/#{commit}"
  end

  def public_commit_url
    public_ref.commit_url(common_commit)
  end

  private

  def load_from_revision_file
    commit = self.class.revision_file_commit
    return unless commit
    @enabled = true
    @local    = RevisionRef.new(commit, nil)
    @origin   = RevisionRef.new(commit, Fennec.config.source_code_url)
    @upstream = RevisionRef.new(nil, Fennec.config.source_code_url, branch: "master")
  end
end
