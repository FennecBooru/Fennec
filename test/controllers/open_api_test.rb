# frozen_string_literal: true

require("test_helper")

# checks the documentation of core pages against what they return
class OpenApiControllerTest < ActionDispatch::IntegrationTest
  context("The api documentation") do
    setup do
      @user = create(:user, created_at: 1.year.ago)
      @admin = create(:admin_user)
      @post = create(:post)
    end

    should("match what's returned for tags") do
      create(:tag)
      create(:tag_alias)
      create(:tag_implication, antecedent_name: "ccc", consequent_name: "ddd")

      assert_matches_openapi(Tag, tags_path(format: :json, search: { hide_empty: false }))
      assert_matches_openapi(TagAlias, tag_aliases_path(format: :json))
      assert_matches_openapi(TagImplication, tag_implications_path(format: :json))
      assert_matches_openapi(TagVersion, tag_versions_path(format: :json)) if TagVersion.any?
    end

    should("match what's returned for bulk update requests") do
      create(:bulk_update_request)

      assert_matches_openapi(BulkUpdateRequest, bulk_update_requests_path(format: :json))
    end

    should("match what's returned for favorites") do
      FavoriteManager.add!(user: @user, post: @post)

      assert_matches_openapi(Favorite, favorites_path(format: :json, user_id: @user.id), as: @user)
    end

    should("match what's returned for notifications") do
      notification = @user.notifications.create!(category: "default", data: {})
      get_auth(notification_path(notification, format: :json), @user)

      assert_response(:success)
      assert_same_elements(openapi_spec.dig("components", "schemas", "Notification", "required"), response.parsed_body.keys)
    end

    should("match what's returned for post votes") do
      post_auth(post_votes_path(@post, format: :json), @user, params: { score: 1 })

      assert_response(:success)
      schema = openapi_spec.dig("paths", "/posts/{post_id}/votes.json", "post", "responses", "200", "content", "application/json", "schema")

      assert_same_elements(schema["required"], response.parsed_body.keys)
      assert_matches_openapi(PostVote, url_for(controller: "posts/votes", action: "index", format: :json, only_path: true), as: @user)
    end

    should("match what's returned for post deletions") do
      @post.delete!(@admin, "test")
      create(:post_deletion_reason) if PostDeletionReason.none?

      assert_matches_openapi(PostDeletion, post_deletions_path(format: :json))
      assert_matches_openapi(PostDeletionReason, post_deletion_reasons_path(format: :json), as: create(:janitor_user))
      assert_matches_openapi(PostEvent, post_events_path(format: :json), optional: openapi_spec.dig("components", "schemas", "PostEvent", "properties").select { |_, value| value["description"]&.start_with?("Only for") }.keys)
    end

    should("match what's returned for logs") do
      ModAction.log!(@admin, :user_level_change, @user, user_id: @user.id, level: "Member", old_level: "Trusted")
      StaffAuditLog.log!(@admin, :min_upload_level_change, new_level: 10, old_level: 0)
      { ModAction => mod_actions_path(format: :json), StaffAuditLog => admin_audit_logs_path(format: :json) }.each do |klass, path|
        schema = openapi_spec.dig("components", "schemas", klass.name)
        get_auth(path, create(:owner_user))

        assert_response(:success)
        record = response.parsed_body.first

        assert_empty(schema["required"] - record.keys)
        assert_empty(record.keys - schema["properties"].keys - ["#{record['subject_type']&.underscore}_id"])
      end
    end

    should("match what's returned for user blocks") do
      @user.blocks.create!(target: create(:user), hide_comments: true)

      assert_matches_openapi(UserBlock, user_blocks_path(@user, format: :json), as: @user)
    end

    should("match what's returned for routes") do
      get(recognize_route_path(format: :json, url: "/posts/1"))

      assert_response(:success)
      assert_empty(openapi_spec.dig("paths", "/route.json", "get", "responses", "200", "content", "application/json", "schema", "required") - response.parsed_body.keys)
    end

    should("match what's returned for posts") do
      schema = openapi_spec.dig("components", "schemas", "Post")
      get(post_path(@post, format: :json))

      assert_response(:success)
      assert_same_elements(schema["properties"].keys, response.parsed_body.keys)
      %w[file score relationships flags tags].each do |name|
        assert_same_elements(schema.dig("properties", name, "properties").keys, response.parsed_body[name].keys, name)
      end
    end

    should("match what's returned for users") do
      schema = openapi_spec.dig("components", "schemas", "User")
      get(user_path(@user, format: :json))

      assert_response(:success)
      assert_empty(schema["required"] - response.parsed_body.keys)
      assert_empty(response.parsed_body.keys - schema["properties"].keys)
      get_auth(me_users_path(format: :json), @user)

      assert_response(:success)
      assert_empty(schema["required"] - response.parsed_body.keys)
      assert_empty(response.parsed_body.keys - schema["properties"].keys)
      assert_includes(response.parsed_body.keys, "blacklisted_tags")
      get_auth(info_user_path(@user, format: :json), @user)

      assert_response(:success)
      assert_same_elements(%w[api throttles], response.parsed_body.keys)
    end

    should("match what's returned for uploads") do
      create(:jpg_upload, uploader: @user)

      assert_matches_openapi(Upload, uploads_path(format: :json), as: create(:janitor_user))
      assert_matches_openapi(UploadMediaAsset, upload_media_assets_path(format: :json), as: create(:janitor_user))
    end

    should("match what's returned for staff notes") do
      janitor = create(:janitor_user)
      StaffNote.create!(user: @user, creator: janitor, creator_ip_addr: "127.0.0.1", body: "note")

      assert_matches_openapi(StaffNote, staff_notes_path(format: :json), as: janitor)
    end

    should("match what's returned for tag categories") do
      assert_matches_openapi(TagCategory, tag_categories_path(format: :json))
    end

    should("match what's returned for audio tracks") do
      create(:audio_track, post: create(:mp4_post), status: "approved")

      assert_matches_openapi(AudioTrack, post_audio_tracks_path(format: :json))
    end

    should("match what's returned for domain icons and site assets") do
      create(:domain_icon)
      create(:site_asset)

      assert_matches_openapi(DomainIcon, domain_icons_path(format: :json))
      assert_matches_openapi(SiteAsset, site_assets_path(format: :json), as: create(:owner_user))
    end

    should("match what's returned for bulk update request imports and versions") do
      owner = create(:owner_user)
      create(:bulk_update_request_import, creator: owner)
      create(:bulk_update_request)

      assert_matches_openapi(BulkUpdateRequestImport, bulk_update_request_imports_path(format: :json), as: owner)
      assert_matches_openapi(BulkUpdateRequestVersion, bulk_update_request_versions_path(format: :json)) if BulkUpdateRequestVersion.any?
    end

    should("match what's returned for the uploader") do
      assert_matches_openapi(UploaderSection, upload_sections_path(format: :json), as: @admin) if UploaderSection.any?
    end

    should("match what's returned for user events") do
      UserEvent.create!(user: @user, category: :login, user_ip_addr: "127.0.0.1", session_id: SecureRandom.uuid, user_agent: "test")

      assert_matches_openapi(UserEvent, user_events_path(format: :json), as: @user)
    end

    should("not depend on who's looking at it") do
      get(spec_api_documentation_path)
      anonymous = response.body
      get_auth(spec_api_documentation_path, create(:owner_user))

      assert_equal(anonymous, response.body)
    end
  end
end
