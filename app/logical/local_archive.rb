# frozen_string_literal: true

module LocalArchive
  ENV_KEY = "fennec.local_archive"
  JWKS_CACHE_KEY = "local_archive:access_jwks"

  # requests through Cloudflare only count if they passed Access, as the tunnel's address could be a local one
  def self.allowed?(request)
    return false unless Fennec.config.local_archive?
    return false if cross_site?(request)
    return access_allowed?(request.headers["Cf-Access-Jwt-Assertion"]) if request.headers["Cf-Connecting-Ip"].present?
    local_address?(request.remote_ip) && known_host?(request)
  end

  # another site can point its domain at the archive's address (DNS rebinding), which makes its requests same-origin
  # both headers are checked, as the page can set X-Forwarded-Host itself if no proxy replaces it
  def self.known_host?(request)
    hosts = [request.get_header("HTTP_HOST"), *request.get_header("HTTP_X_FORWARDED_HOST")&.split(",")]
    hosts.compact.all? { |host| allowed_host?(host.strip) }
  end

  def self.allowed_host?(host)
    name = strip_port(host)
    return true if ["localhost", Fennec.config.domain, *Fennec.config.local_archive_hosts].any? { |allowed| strip_port(allowed) == name }
    IPAddr.new(name).present?
  rescue IPAddr::Error
    false
  end

  def self.strip_port(host)
    host.downcase.sub(/:\d+\z/, "")
  end

  # CORS allows any origin, so another site could read responses through a visitor's browser. Links from other sites are fine
  def self.cross_site?(request)
    # browsers don't send Sec-Fetch-* over plain http, but cross-origin fetches always have an Origin
    return true if request.origin.present? && request.origin != request.base_url
    return false unless request.headers["Sec-Fetch-Site"].in?(%w[cross-site same-site])
    !(request.get? && request.headers["Sec-Fetch-Mode"] == "navigate" && request.headers["Sec-Fetch-Dest"] == "document")
  end

  def self.local_address?(ip_addr)
    addr = IPAddr.new(ip_addr.to_s)
    Fennec.config.local_archive_networks.any? { |network| IPAddr.new(network).include?(addr) }
  rescue IPAddr::Error
    false
  end

  def self.access_allowed?(token)
    team_domain = Fennec.config.local_archive_access_team_domain.presence
    audience = Fennec.config.local_archive_access_audience.presence
    return false if token.blank? || team_domain.nil? || audience.nil?
    JWT.decode(token, nil, true, algorithms: %w[RS256], jwks: method(:access_jwks), aud: audience, verify_aud: true, iss: "https://#{team_domain}", verify_iss: true)
    true
  rescue JWT::DecodeError
    false
  end

  # the keys Access signs with, fetched again when a token has one that isn't known yet, as they rotate
  def self.access_jwks(options = {})
    Rails.cache.delete(JWKS_CACHE_KEY) if options[:kid_not_found] && Rails.cache.write("#{JWKS_CACHE_KEY}:refetched", true, unless_exist: true, expires_in: 5.minutes)
    Rails.cache.fetch(JWKS_CACHE_KEY, expires_in: 1.hour) { fetch_access_jwks }
  end

  def self.fetch_access_jwks
    response = Faraday.get("https://#{Fennec.config.local_archive_access_team_domain}/cdn-cgi/access/certs")
    raise(JWT::DecodeError, "couldn't get the Access keys (#{response.status})") unless response.success?
    JSON.parse(response.body).slice("keys")
  end

  def self.owner
    User.where(level: User::Levels::OWNER).order(:id).first
  end
end
