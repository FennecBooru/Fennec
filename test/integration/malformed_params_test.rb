# frozen_string_literal: true

require("test_helper")

class MalformedParamsTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create(:admin_user, created_at: 1.month.ago)
    @auth = { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials(@admin.name, create(:api_key, user: @admin).key) }
  end

  should("treat non-scalar top level params as strings or leave them out") do
    get("/posts.json?tags[]=a")

    assert_response(:success)
    get("/posts.json?tags[a]=b")

    assert_response(:success)
    get("/posts.json?limit[]=1")

    assert_response(:success)
    get("/wiki/show_or_new.json?title[a]=x")

    assert_response(:success)
  end

  should("reject invalid ip searches") do
    get("/users.json?search[ip_addr]=garbage", headers: @auth)

    assert_response(:unprocessable_content)
    get("/users.json?search[ip_addr]=1.2.3.4/99", headers: @auth)

    assert_response(:unprocessable_content)
    get("/moderator/ip_addrs.json?search[ip_addr]=127.0.0.1,garbage", headers: @auth)

    assert_response(:unprocessable_content)
    get("/users.json?search[ip_addr]=127.0.0.1/24", headers: @auth)

    assert_response(:success)
  end

  should("reject malformed authorization headers") do
    ["Bearer", "Basic ###", "Basic #{Base64.strict_encode64('nocolon')}", "Basic #{Base64.strict_encode64("\xFF:\xFE".b)}", "Token abc"].each do |header|
      get("/posts.json", headers: { "Authorization" => header })

      assert_response(:unauthorized, header)
    end
  end
end
