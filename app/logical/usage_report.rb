# frozen_string_literal: true

# Anonymous usage statistics, sent once a day unless they're turned off. This isn't Telemetry, which goes to the
# site's own server. Nothing here should identify the site or its users
module UsageReport
  module_function

  SCHEMA = 1
  PUBLIC_SOURCE_URL = "https://github.com/FennecBooru/Fennec"
  # keeps the first report until the daily run after the notice starts showing
  GRACE_PERIOD = 20.hours
  MAX_DELAY = 12.hours
  # exact numbers could be matched to the stats page
  POSTS = { "<1k" => 1_000, "1k-10k" => 10_000, "10k-50k" => 50_000, "50k-250k" => 250_000, "250k-1m" => 1_000_000, "1m+" => Float::INFINITY }.freeze
  USERS = { "<100" => 100, "100-1k" => 1_000, "1k-10k" => 10_000, "10k-50k" => 50_000, "50k+" => Float::INFINITY }.freeze
  STORAGE = { "<10GB" => 10.gigabytes, "10GB-100GB" => 100.gigabytes, "100GB-1TB" => 1.terabyte, "1TB-10TB" => 10.terabytes, "10TB+" => Float::INFINITY }.freeze

  # true or false when the site's config decides it, instead of the admin config
  def configured
    Fennec.config.usage_reports.enabled
  end

  def available?
    Fennec.config.usage_reports.endpoint.present? && (configured.nil? ? Rails.env.production? : configured)
  end

  def enabled?
    available? && (configured || AdminConfig.enable_usage_reports?)
  end

  def show_notice?(user)
    user.is_owner? && configured.nil? && enabled? && UsageReportState.instance.notice_dismissed_at.nil?
  end

  # spread out so every site doesn't send at the same time
  def enqueue!
    return unless enabled?
    return if configured.nil? && UsageReportState.instance.created_at.after?(GRACE_PERIOD.ago)
    UsageReportJob.set(wait: rand(MAX_DELAY.to_i).seconds).perform_later
  end

  def custom_secret?
    Fennec.config.usage_reports.secret.present?
  end

  # The install id is the public key, and requests are signed with the private one. The server can check them
  # without knowing the secret
  def key
    secret = custom_secret? ? Fennec.config.usage_reports.secret : UsageReportState.instance.secret
    raise(ArgumentError, "FENNEC_USAGE_REPORTS_SECRET must be 64 hex characters") unless secret.match?(/\A\h{64}\z/)
    OpenSSL::PKey.new_raw_private_key("ED25519", [secret].pack("H*"))
  end

  def instance_id
    key.raw_public_key.unpack1("H*")
  end

  def resettable?
    Fennec.config.usage_reports.allow_configure? && !custom_secret?
  end

  def deletable?
    Fennec.config.usage_reports.allow_configure? && available?
  end

  # for testing, otherwise it's only sent by the daily job
  def sendable?
    Rails.env.development? && enabled?
  end

  def payload
    { instance: instance_id, schema: SCHEMA, data: data }
  end

  def data
    {
      version:       version,
      environment:   Rails.env.to_s,
      ruby:          RUBY_VERSION,
      postgres:      (ApplicationRecord.connection.database_version / 10_000).to_s,
      elasticsearch: elasticsearch_version,
      posts:         range(POSTS, Post.count),
      users:         range(USERS, User.count),
      storage:       range(STORAGE, Post.file_sizes[:total]),
      features:      features,
      plugins:       plugins,
    }.compact
  end

  def send!
    return unless enabled?
    request(:post, "reports", payload.to_json)
    UsageReportState.instance.update!(last_sent_at: Time.now)
  end

  # deletes everything this site has sent, and starts over with a new id unless its secret is in the config
  def delete!
    request(:delete, "instances/#{instance_id}")
    UsageReportState.instance.reset_instance!
  end

  def request(method, path, body = "")
    connection = conn
    timestamp = Time.now.to_i.to_s
    signature = key.sign(nil, [timestamp, method.to_s.upcase, connection.build_url(path).path, body].join("\n"))
    connection.run_request(method, path, body.presence, { "X-Timestamp" => timestamp, "X-Signature" => signature.unpack1("H*") })
  end

  # the default headers have the site's name
  def conn
    options = Fennec.config.faraday_options.merge(url: "#{Fennec.config.usage_reports.endpoint.chomp('/')}/", headers: { user_agent: "Fennec", content_type: "application/json" })
    Faraday.new(options) { |c| c.response(:raise_error) }
  end

  # The newest public commit the site is based on, or its release. Commits that aren't public could identify a fork
  def version
    git = GitHelper.instance
    return unless git.enabled? && git.local.commit
    public_ref = GitHelper::RevisionRef.new(nil, PUBLIC_SOURCE_URL, branch: "master")
    comparison = GitHelper::RemoteComparison.new(GitHelper::RevisionRef.new(git.local.commit, PUBLIC_SOURCE_URL), public_ref)
    return unless comparison.found?
    return git.local.tag if comparison.common == git.local.commit && git.local.tag&.match?(/\A\d+\.\d+\.\d+\z/)
    comparison.common.first(8)
  end

  def elasticsearch_version
    DocumentStore.client.info.dig("version", "number") unless DocumentStore.sql_search?
  end

  # by name, without ones that are hidden
  def plugins
    Fennec::Plugin.installed.reject(&:hidden_from_usage_reports?).sort_by(&:name).to_h { |plugin| [plugin.name, plugin.version] }
  end

  # without ones from plugins, as those can be hidden
  def features
    Feature.definitions.select { |feature| AdminConfig.column_names.include?(feature.column.to_s) && Feature.enabled?(feature.name) }.map(&:name).sort
  end

  def range(ranges, value)
    ranges.find { |_name, max| value < max }.first
  end
end
