# frozen_string_literal: true

require("test_helper")

class SensitiveParamsTest < ActiveSupport::TestCase
  should("filter the password reset key, but only as the whole name") do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters).filter("key" => "a", "monkey" => "b", "api_key" => "c")

    assert_equal({ "key" => "[FILTERED]", "monkey" => "b", "api_key" => "[FILTERED]" }, filtered)
  end

  should("filter values in a url's query string") do
    assert_equal("/users/password_reset/edit?uid=1&key=[FILTERED]", SensitiveParams.filter_url("/users/password_reset/edit?uid=1&key=abc"))
    assert_equal("http://x.test/posts?login=a&api_key=[FILTERED]&user%5Bpassword%5D=[FILTERED]&page=2", SensitiveParams.filter_url("http://x.test/posts?login=a&api_key=b&user%5Bpassword%5D=c&page=2"))
    assert_equal("/posts", SensitiveParams.filter_url("/posts"))
    assert_nil(SensitiveParams.filter_url(nil))
  end

  should("strip the key from a path") do
    assert_equal("/posts?page=2", SensitiveParams.strip_from_path("/posts?key=abc&page=2"))
    assert_equal("/posts", SensitiveParams.strip_from_path("/posts?key=abc"))
    assert_equal("/posts?monkey=1", SensitiveParams.strip_from_path("/posts?monkey=1"))
  end

  should("filter credential headers") do
    filtered = SensitiveParams.filter_headers("Cookie" => "a", "Authorization" => "b", "set-cookie" => "c", "Referer" => "/x?key=d", "Accept" => "e")

    assert_equal({ "Cookie" => "[FILTERED]", "Authorization" => "[FILTERED]", "set-cookie" => "[FILTERED]", "Referer" => "/x?key=[FILTERED]", "Accept" => "e" }, filtered)
  end
end
