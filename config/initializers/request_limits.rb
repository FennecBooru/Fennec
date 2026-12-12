# frozen_string_literal: true

# Rack's form limits, applied to GET query strings and JSON bodies too. See Middleware::RequestLimits
limits = Middleware::RequestLimits

# set here rather than through RACK_* env vars, which Rack only reads when it's first loaded
Rack::Utils.default_query_parser = Rack::QueryParser.make_default(
  limits::DEPTH_LIMIT,
  bytesize_limit: limits::BYTESIZE_LIMIT,
  params_limit:   limits::PARAMS_LIMIT,
)

# GET query strings, Rails' default depth is 100
ActionDispatch::ParamBuilder.default = ActionDispatch::ParamBuilder.make_default(limits::DEPTH_LIMIT)

ActionDispatch::QueryParser.singleton_class.prepend(Module.new do
  def each_pair(query_string, separator = nil)
    return super unless block_given?
    return super if separator.present? && separator != "&"

    query_string ||= ""
    if query_string.bytesize > Middleware::RequestLimits::BYTESIZE_LIMIT
      raise(Rack::QueryParser::QueryLimitError, "total query size exceeds limit (#{Middleware::RequestLimits::BYTESIZE_LIMIT})")
    end

    params_count = query_string.empty? ? 0 : query_string.count("&") + 1
    if params_count > Middleware::RequestLimits::PARAMS_LIMIT
      raise(Rack::QueryParser::QueryLimitError, "total number of query parameters (#{params_count}) exceeds limit (#{Middleware::RequestLimits::PARAMS_LIMIT})")
    end

    super
  end
end)

# JSON bodies, the same as Rails 8.1's default json parser plus the limits. Recheck on upgrade
ActionDispatch::Request.parameter_parsers = ActionDispatch::Request.parameter_parsers.merge(
  json: ->(raw_post) do
    data = ActiveSupport::JSON.decode(raw_post, max_nesting: limits::DEPTH_LIMIT)
    if limits.params_limit_exceeded?(data)
      raise(Rack::QueryParser::QueryLimitError, "total number of parameters exceeds limit (#{limits::PARAMS_LIMIT})")
    end
    data.is_a?(Hash) ? data : { _json: data }
  end,
)
