# frozen_string_literal: true

require("test_helper")

class DtextPreviewsControllerTest < ActionDispatch::IntegrationTest
  context("The dtext previews controller") do
    setup do
      @user = create(:user)
    end

    context("create action") do
      should("render") do
        post_auth(dtext_preview_path(format: :json), @user, params: { body: "h1. Touhou\n\n* [[touhou]]" })

        assert_response(:success)
        assert_includes(response.parsed_body["html"], "Touhou")
      end

      should("require a login") do
        post(dtext_preview_path(format: :json), params: { body: "test" })

        assert_response(:forbidden)
      end

      should("treat a non-string body as empty") do
        post_auth(dtext_preview_path(format: :json), @user, params: { body: { a: "b" }, inline: ["x"] })

        assert_response(:success)
        assert_not_includes(response.parsed_body["html"], "b")
      end

      should("reject bodies longer than the largest dtext field") do
        stub_admin_config(:wiki_page_max_size, 20)
        DtextPreviewsController::SIZE_SETTINGS.excluding(:wiki_page_max_size).each { |setting| stub_admin_config(setting, 10) }
        post_auth(dtext_preview_path(format: :json), @user, params: { body: "a" * 20 })

        assert_response(:success)

        post(dtext_preview_path(format: :json), params: { body: "a" * 21 })

        assert_response(:content_too_large)
        assert_match(/max 20 characters/, response.parsed_body["message"])
      end

      should("count against the api limit") do
        login_as(@user)
        60.times { post(dtext_preview_path(format: :json), params: { body: "test" }) }

        assert_response(:success)

        post(dtext_preview_path(format: :json), params: { body: "test" })

        assert_response(:too_many_requests)
      end

      should("require a csrf token for cookie logins") do
        login_as(@user)
        ActionController::Base.allow_forgery_protection = true
        begin
          post(dtext_preview_path(format: :json), params: { body: "test" })
        ensure
          ActionController::Base.allow_forgery_protection = false
        end

        assert_response(:forbidden)
      end
    end
  end
end

class WikiDtextPreviewsControllerTest < ActionDispatch::IntegrationTest
  context("The dtext previews controller") do
    setup do
      @user = create(:user)
      create(:wiki_page, title: "preview_chart", body: "Chart content")
    end

    should("expand wiki includes when asked to") do
      post_auth(dtext_preview_path(format: :json), @user, params: { body: "[include=preview_chart]", wiki_includes: "true" })

      assert_includes(response.parsed_body["html"], "Chart content")
    end

    should("not expand wiki includes otherwise") do
      post_auth(dtext_preview_path(format: :json), @user, params: { body: "[include=preview_chart]" })

      assert_includes(response.parsed_body["html"], "[include=preview_chart]")
      assert_not_includes(response.parsed_body["html"], "Chart content")
    end

    should("not expand wiki includes when the wiki is off") do
      stub_admin_config(:enable_wiki, false)
      post_auth(dtext_preview_path(format: :json), @user, params: { body: "[include=preview_chart]", wiki_includes: "true" })

      assert_not_includes(response.parsed_body["html"], "Chart content")
    end

    should("ask for includes from the wiki form") do
      get_auth(new_wiki_page_path, @user)

      assert_select(".dtext-formatter[data-preview='#{{ wiki_includes: true }.to_json}']")
    end
  end
end
