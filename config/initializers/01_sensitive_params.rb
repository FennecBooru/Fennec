# frozen_string_literal: true

module SensitiveParams
  # Common values for Rails query parameter filtering
  PARAMS = %i[passw secret token _key crypt salt certificate otp ssn email].freeze
  # only matched as the whole name, too generic for a partial match
  EXACT_PARAMS = %w[key].freeze
  HEADERS = %w[authorization proxy-authorization cookie set-cookie].freeze

  def self.to_rails_filters
    PARAMS + EXACT_PARAMS.map { |name| /\A#{Regexp.escape(name)}\z/ }
  end

  # drops exact-match params from a path's query string, before it's nested in a return url
  def self.strip_from_path(path)
    base, query = path.to_s.split("?", 2)
    return path if query.nil?
    kept = query.split("&").reject { |pair| EXACT_PARAMS.include?(CGI.unescape(pair.split("=", 2).first)) }
    kept.empty? ? base : "#{base}?#{kept.join('&')}"
  end

  # replaces the values of filtered params in a url's query string, for logging
  def self.filter_url(url)
    base, query = url.to_s.split("?", 2)
    return url if query.nil?
    @filter ||= ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    query = query.split("&").map do |pair|
      name, value = pair.split("=", 2)
      next pair if value.nil?
      "#{name}=#{@filter.filter(CGI.unescape(name) => value).values.first}"
    end
    "#{base}?#{query.join('&')}"
  end

  def self.filter_headers(headers)
    headers.to_h do |name, value|
      case name.to_s.downcase
      when *HEADERS then [name, "[FILTERED]"]
      when "referer" then [name, filter_url(value)]
      else [name, value]
      end
    end
  end
end
