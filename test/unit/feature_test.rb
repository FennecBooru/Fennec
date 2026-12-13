# frozen_string_literal: true

require("test_helper")

class FeatureTest < ActiveSupport::TestCase
  def post_keys
    hashes = [@post.serializable_hash(user: @user), @post.thumbnail_attributes(@user), PostPresenter.post_attribute_attribute(@post)]
    hashes.flat_map { |hash| hash.keys + (hash[:flags].is_a?(Hash) ? hash[:flags].keys : []) }
  end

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
    Feature.definitions.select { |feature| feature.owned.any? }.each do |feature| # rubocop:disable Metrics/BlockLength
      context("with #{feature.name} disabled") do
        setup do
          @user = create(:user)
          @post = create(:post, uploader: @user)
          @owned = Feature::OWNED_KINDS.index_with { [] }.merge(feature.owned)
          @post_keys = post_keys
          @throttles = UserInfo.new(@user).throttles.keys
          @user_attributes = UserPolicy.new(@user, @user).api_attributes
          stub_admin_config(feature.column, false)
        end

        if feature.owned.key?(:metatags)
          should("ignore its metatags in searches, and refuse them when changing posts") do
            @owned[:metatags].each do |metatag|
              name, value = metatag.split(":")

              assert_includes(TagQuery::METATAGS, name)
              if value
                assert_not_includes(PostSearch::Fields.find(name).options.map(&:second), value)
              else
                assert_nil(PostSearch::Fields.find(name))
              end

              queries = value ? [metatag, "-#{metatag}", "#{name}:\"#{value}\""] : ["#{name}:1", "-#{name}:any", "~#{name.upcase}:true"]
              queries.each do |query|
                assert_equal(TagQuery.new("", @user).q, TagQuery.new(query, @user).q, query)
                assert_raises(TagQuery::TermNotAllowedError, query) { TagQuery.ensure_metatags_enabled!("aaa (#{query} bbb)") }
              end
            end
          end
        end

        should("leave its attributes out") do
          # some are only in the exports
          columns = (Post.column_names + PostVersion.column_names).map(&:to_sym)

          @owned[:post_attributes].each { |attribute| assert_includes(@post_keys + columns, attribute) }
          @owned[:user_attributes].each { |attribute| assert_includes(@user_attributes, attribute) }
          @owned[:throttles].each { |throttle| assert_includes(@throttles, throttle) }

          assert_empty(post_keys & @owned[:post_attributes])
          assert_empty(PostVersionPolicy.new(@user, @post.versions.first).api_attributes & @owned[:post_attributes])
          assert_empty(UserPolicy.new(@user, @user).api_attributes & @owned[:user_attributes])
          assert_empty(UserInfo.new(@user).throttles.keys & @owned[:throttles])
        end

        if feature.owned.key?(:models)
          should("not allow reporting its models") do
            @owned[:models].each do |model|
              assert_includes(Ticket::MODELS[:types], model)
              assert_not(Ticket.new(model_type: model, creator: @user).can_create_for?(@user))
            end
          end
        end

        should("not export its data") do
          Fennec.config.stubs(:eris_database_url).returns(nil)
          stub_admin_config(:enable_db_exports, true)

          assert_empty(@owned[:exports] - DbExportJob::EXPORTS.keys)
          DbExportJob.perform_now

          assert_equal(DbExportJob::EXPORTS.keys.sort - @owned[:exports], DbExport.pluck(:name).sort)
          %w[posts post_versions].each do |name|
            assert_empty(DbExport.find_by!(name: name).columns.keys & @owned[:post_attributes].map(&:to_s))
          end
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
