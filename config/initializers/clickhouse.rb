# frozen_string_literal: true

require_relative("../../app/logical/reports")

# click_house passes the options as a hash, which json 3 doesn't allow
class ClickHouseJsonParser < ClickHouse::Middleware::ResponseBase
  Faraday::Response.register_middleware(self => self)

  def on_complete(env)
    return unless content_type?(env, content_type)
    env.body = JSON.parse(env.body, **config.json_load_options) if env.body.present?
  end
end

if Reports.configured?
  ClickHouse.config do |config|
    config.url = Fennec.config.clickhouse_url
    config.json_parser = ClickHouseJsonParser
  end
end
