# frozen_string_literal: true

require("test_helper")

class FeatureTest < ActiveSupport::TestCase
  context("Feature") do
    should("read the admin config column") do
      assert(Feature.enabled?(:forums))

      stub_admin_config(:enable_forums, false)

      assert_not(Feature.enabled?(:forums))
    end

    should("raise for unknown features") do
      assert_raises(ArgumentError) { Feature.enabled?(:nonexistent) }
    end

    should("have a column for every feature") do
      Feature.definitions.each do |feature|
        assert_includes(AdminConfig.column_names, feature.column.to_s, feature.name)
      end
    end

    should("only list what disabled features own") do
      assert_empty(Feature.disabled(:metatags))

      stub_admin_config(:enable_pools, false)

      assert_equal(%w[pool inpool], Feature.disabled(:metatags))
      assert_raises(ArgumentError) { Feature.disabled(:nonexistent) }
    end

    # checks everything declared in the registry, so features are covered as soon as they declare what they own
    Feature.definitions.select { |feature| feature.owned.any? }.each do |feature|
      context("with #{feature.name} disabled") do
        setup do
          @user = create(:user)
          @post = create(:post, uploader: @user)
          @owned = Feature::OWNED_KINDS.index_with { [] }.merge(feature.owned)
          @post_keys = [@post.serializable_hash(user: @user).keys + @post.thumbnail_attributes(@user).keys].flatten
          @throttles = UserInfo.new(@user).throttles.keys
          @user_attributes = UserPolicy.new(@user, @user).api_attributes
          stub_admin_config(feature.column, false)
        end

        should("ignore its metatags in searches, and refuse them when changing posts") do
          @owned[:metatags].each do |metatag|
            assert_includes(TagQuery::METATAGS, metatag)
            assert_nil(PostSearch::Fields.find(metatag))

            ["#{metatag}:1", "-#{metatag}:any", "~#{metatag.upcase}:true"].each do |query|
              assert_equal(TagQuery.new("", @user).q, TagQuery.new(query, @user).q, query)
              assert_raises(TagQuery::TermNotAllowedError, query) { TagQuery.ensure_metatags_enabled!("aaa (#{query} bbb)") }
            end
          end
        end

        should("leave its attributes out") do
          @owned[:post_attributes].each { |attribute| assert_includes(@post_keys, attribute) }
          @owned[:user_attributes].each { |attribute| assert_includes(@user_attributes, attribute) }
          @owned[:throttles].each { |throttle| assert_includes(@throttles, throttle) }

          assert_empty(@post.serializable_hash(user: @user).keys & @owned[:post_attributes])
          assert_empty(@post.thumbnail_attributes(@user).keys & @owned[:post_attributes])
          assert_empty(UserPolicy.new(@user, @user).api_attributes & @owned[:user_attributes])
          assert_empty(UserInfo.new(@user).throttles.keys & @owned[:throttles])
        end

        should("not allow reporting its models") do
          @owned[:models].each do |model|
            assert_includes(Ticket::MODELS[:types], model)
            assert_not(Ticket.new(model_type: model, creator: @user).can_create_for?(@user))
          end
        end

        should("not export its data") do
          Fennec.config.stubs(:eris_database_url).returns(nil)
          stub_admin_config(:enable_db_exports, true)

          assert_empty(@owned[:exports] - DbExportJob::EXPORTS.keys)
          DbExportJob.perform_now

          assert_equal(DbExportJob::EXPORTS.keys.sort - @owned[:exports], DbExport.pluck(:name).sort)
          assert_empty(DbExport.find_by!(name: "posts").columns.keys & @owned[:post_attributes].map(&:to_s))
          assert_empty(DbExport.find_by!(name: "users").columns.keys & @owned[:user_attributes].map(&:to_s))
        end
      end
    end

    should("only stay available to staff for features with staff access") do
      stub_admin_config(:enable_wiki, false)
      stub_admin_config(:enable_forums, false)

      assert(Feature.available?(:wiki, create(:moderator_user)))
      assert_not(Feature.available?(:wiki, create(:user)))
      assert_not(Feature.available?(:forums, create(:moderator_user)))
    end
  end
end
