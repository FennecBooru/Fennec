# frozen_string_literal: true

require("test_helper")

class UploadWhitelistsControllerTest < ActionDispatch::IntegrationTest
  context("The upload whitelists controller") do
    setup do
      @admin = create(:admin_user)
      @whitelist = create(:upload_whitelist, pattern: "https://example.com/*")
    end

    context("when the whitelist is disabled") do
      setup do
        stub_admin_config(:enable_upload_whitelist, false)
      end

      should("not show the whitelist") do
        assert_feature_unavailable([upload_whitelists_path, new_upload_whitelist_path, edit_upload_whitelist_path(@whitelist)], as: @admin)

        get_auth(site_map_path, @admin)

        assert_select("a[href='#{upload_whitelists_path}']", count: 0)
      end

      should("still check urls for the uploader") do
        Addrinfo.stubs(:getaddrinfo).returns([Addrinfo.tcp("93.184.216.34", 0)])
        get_auth(is_allowed_upload_whitelists_path, create(:user), params: { url: "https://anywhere.example/a.png", format: :json })

        assert_response(:success)
        assert(response.parsed_body["is_allowed"])
      end
    end

    should("search by allowed and reason") do
      UploadWhitelist.delete_all
      allowed = create(:upload_whitelist, pattern: "https://a.example/*", allowed: true)
      blocked = create(:upload_whitelist, pattern: "https://b.example/*", allowed: false, reason: "bad site")
      { { allowed: true } => allowed, { allowed: false } => blocked, { reason: "bad*" } => blocked }.each do |search, whitelist|
        get(upload_whitelists_path(format: :json), params: { search: search })

        assert_equal([whitelist.id], response.parsed_body.pluck("id"))
      end
    end

    should("update") do
      whitelist = create(:upload_whitelist, pattern: "https://a.example/*")
      put_auth(upload_whitelist_path(whitelist), create(:admin_user), params: { upload_whitelist: { note: "new" } })

      assert_redirected_to(upload_whitelists_path)
      assert_equal("new", whitelist.reload.note)
      put_auth(upload_whitelist_path(whitelist, format: :json), create(:admin_user), params: { upload_whitelist: { note: "newer" } })

      assert_response(:no_content)
      assert_equal("newer", whitelist.reload.note)
    end
  end
end
