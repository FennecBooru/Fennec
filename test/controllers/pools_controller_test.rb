# frozen_string_literal: true

require("test_helper")

class PoolsControllerTest < ActionDispatch::IntegrationTest
  context("The pools controller") do
    setup do
      @user = create(:user)
      @mod = create(:moderator_user)
      @post = create(:post)
      @pool = create(:pool)
    end

    context("index action") do
      should("list all pools") do
        get(pools_path)

        assert_response(:success)
      end

      should("list all pools (with search)") do
        get(pools_path, params: { search: { name_matches: @pool.name } })

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get(pools_path)
          access.gte(User::Levels::ANONYMOUS).json.get(pools_path)
        end
      end

      context("search parameters") do
        subject { pools_path }
        setup do
          PoolVersion.delete_all
          Pool.delete_all
          @creator = create(:user)
          @admin = create(:admin_user)
          @wiki = create(:wiki_page, title: "bar")
          @post = create(:post, tag_string: "artist:baz")
          @pool = with_inline_jobs { create(:pool, creator: @creator, creator_ip_addr: "127.0.0.2", name: "foo", description: "[[bar]] qux", category: "series", is_ongoing: true, post_ids: [@post.id]) }
          @pool.reload
        end

        asserts do
          search(:is_ongoing, "true").records { [@pool] }
          search(:is_indexing, "false").records { [@pool] }
          search(:category, "series").records { [@pool] }
          search(:name_matches, "foo").records { [@pool] }
          search(:description_matches, "qux").records { [@pool] }
          search(:any_artist_name_matches, "baz").records { [@pool] }
          search(:any_artist_name_like, "baz").records { [@pool] }
          search(:linked_to, "bar").records { [@pool] }
          search(:not_linked_to, "baz").records { [@pool] }
          search(:creator_id).value { @creator.id }.records { [@pool] }
          search(:creator_name).value { @creator.name }.records { [@pool] }
          search(:ip_addr, "127.0.0.2").records { [@pool] }.user { @admin }
          search.shared.records { [@pool] }
        end

        should("ignore the artist searches when pool artists are disabled") do
          other = create(:pool)
          stub_admin_config(:enable_pool_artists, false)
          get(pools_path(format: :json), params: { search: { any_artist_name_matches: "baz" } })

          assert_same_elements([@pool.id, other.id], response.parsed_body.pluck("id"))
          assert_not(response.parsed_body.first.key?("artist_names"))
        end
      end
    end

    context("show action") do
      should("render") do
        get(pool_path(@pool))

        assert_response(:success)
      end

      should("not show the indexing notice when the pool isn't indexing") do
        get(pool_path(@pool))

        assert_select(".indexing-notice", false)
      end

      should("show the indexing notice while the pool is indexing") do
        @pool.update_column(:is_indexing, true)
        get(pool_path(@pool))

        assert_select(".indexing-notice")
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get { pool_path(@pool) }
          access.gte(User::Levels::ANONYMOUS).json.get { pool_path(@pool) }
        end
      end
    end

    context("gallery action") do
      should("render") do
        get(gallery_pools_path)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get(gallery_pools_path)
        end
      end
    end

    context("new action") do
      should("render") do
        get_auth(new_pool_path, @user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).get(new_pool_path)
        end
      end
    end

    context("create action") do
      should("create a pool") do
        assert_difference("Pool.count", 1) do
          post_auth(pools_path, @user, params: { pool: { name: "xxx", description: "abc" } })
        end
      end

      context("min_edit_level") do
        setup do
          @post2 = create(:post, min_edit_level: User::Levels::TRUSTED)
        end

        should("prevent adding posts when the editors level is lower") do
          post_auth(pools_path, @user, params: { pool: { name: "xxx", description: "abc", post_ids: [@post.id, @post2.id] }, format: :json })

          assert_response(:unprocessable_entity)
        end

        should("allow adding posts when the editors level is higher") do
          post_auth(pools_path, @mod, params: { pool: { name: "xxx", description: "abc", post_ids: [@post.id, @post2.id] }, format: :json })

          assert_response(:success)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).post(pools_path).params do |user|
            user.update_column(:created_at, 1.year.ago)
            { pool: { name: "pool_#{SecureRandom.hex(6)}" } }
          end.success(:redirect)
          access.gte(User::Levels::MEMBER).json.post(pools_path).params do |user|
            user.update_column(:created_at, 1.year.ago)
            { pool: { name: "pool_#{SecureRandom.hex(6)}" } }
          end
        end
      end
    end

    context("edit action") do
      should("render") do
        get_auth(edit_pool_path(@pool), @user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).get { edit_pool_path(@pool) }
        end
      end
    end

    context("update action") do
      should("update a pool") do
        put_auth(pool_path(@pool), @user, params: { pool: { name: "xyz", post_ids: [@post.id] } })

        assert_equal("xyz", @pool.reload.name)
        assert_equal([@post.id], @pool.post_ids)
      end

      should("not allow updating unpermitted attributes") do
        put_auth(pool_path(@pool), @user, params: { pool: { post_count: -42 } })

        assert_equal(0, @pool.post_count)
      end

      context("min_edit_level") do
        setup do
          @post2 = create(:post, min_edit_level: User::Levels::TRUSTED)
          @post3 = create(:post)
          @pool.add!(@post3, @user)
          @post3.update_column(:min_edit_level, User::Levels::TRUSTED)
        end

        should("prevent adding posts when the editors level is lower") do
          put_auth(pool_path(@pool), @user, params: { pool: { name: "xyz", post_ids: [@post2.id] }, format: :json })

          assert_response(:unprocessable_entity)
        end

        should("allow adding posts when the editors level is higher") do
          put_auth(pool_path(@pool), @mod, params: { pool: { name: "xyz", post_ids: [@post2.id] }, format: :json })

          assert_response(:success)
        end

        should("prevent removing posts when the editors level is lower") do
          put_auth(pool_path(@pool), @user, params: { pool: { name: "xyz", post_ids: [@post.id] }, format: :json })

          assert_response(:unprocessable_entity)
        end

        should("allow removing posts when the editors level is higher") do
          put_auth(pool_path(@pool), @mod, params: { pool: { name: "xyz", post_ids: [@post.id] }, format: :json })

          assert_response(:success)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).put { pool_path(@pool) }.params({ pool: { name: "foobar" } }).success(:redirect)
          access.gte(User::Levels::MEMBER).json.put { pool_path(@pool) }.params({ pool: { name: "foobar" } })
        end
      end
    end

    context("destroy action") do
      should("destroy a pool") do
        delete_auth(pool_path(@pool), @mod)
        assert_raises(ActiveRecord::RecordNotFound) do
          @pool.reload
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).delete { pool_path(@pool) }.success(:redirect)
          access.gte(User::Levels::JANITOR).json.delete { pool_path(@pool) }.success(:no_content)
        end
      end
    end

    context("revert action") do
      setup do
        @post2 = create(:post)
        @pool = create(:pool, post_ids: [@post.id])
        @pool.update_with(@user, post_ids: [@post.id, @post2.id])
      end

      should("revert to a previous version") do
        @pool.reload
        version = @pool.versions.first

        assert_equal([@post.id], version.post_ids)
        put_auth(revert_pool_path(@pool), @mod, params: { version_id: version.id })
        @pool.reload

        assert_equal([@post.id], @pool.post_ids)
      end

      should("not allow reverting to a previous version of another pool") do
        @pool2 = create(:pool)
        put_auth(revert_pool_path(@pool), @user, params: { version_id: @pool2.versions.first.id })
        @pool.reload

        assert_not_equal(@pool.name, @pool2.name)
        assert_response(:missing)
      end

      context("access control") do
        setup { @pool.update(name: "pool_foobar") }

        asserts do
          access.gte(User::Levels::MEMBER).put { revert_pool_path(@pool) }.params { { version_id: @pool.versions.last.id } }.success(:redirect)
          access.gte(User::Levels::MEMBER).json.put { revert_pool_path(@pool) }.params { { version_id: @pool.versions.last.id } }
        end
      end
    end

    context("clear_indexing action") do
      setup { @admin = create(:admin_user) }

      should("clear the indexing flag") do
        @pool.update_column(:is_indexing, true)
        put_auth(clear_indexing_pool_path(@pool), @admin)

        assert_not(@pool.reload.is_indexing?)
      end

      should("not allow non-admins to clear it") do
        @pool.update_column(:is_indexing, true)
        put_auth(clear_indexing_pool_path(@pool), @user, params: { format: :json })

        assert_response(:forbidden)
        assert_predicate(@pool.reload, :is_indexing?)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).put { clear_indexing_pool_path(@pool) }.success(:redirect)
          access.gte(User::Levels::ADMIN).json.put { clear_indexing_pool_path(@pool) }
        end
      end
    end

    context("order action") do
      should("render") do
        get_auth(edit_pool_order_path(@pool), @user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).get { edit_pool_order_path(@pool) }
        end
      end
    end

    context("when pools are disabled") do
      setup do
        stub_admin_config(:enable_pools, false)
        @pool.add!(@post, @user)
      end

      should("not be available") do
        assert_feature_unavailable([pools_path, gallery_pools_path, pool_path(@pool), new_pool_path, edit_pool_order_path(@pool), pool_versions_path], as: @mod)
      end

      should("not allow adding posts to pools") do
        post_auth(add_to_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })

        assert_response(:forbidden)
      end

      should("hide the pool links") do
        get_auth(post_path(@post), @user)

        assert_response(:success)
        assert_select("a[href='#{gallery_pools_path}']", count: 0)
        assert_select("#pool", count: 0)
        assert_select(".pool-nav", count: 0)

        get_auth(site_map_path, @user)

        assert_select("a[href='#{pools_path}']", count: 0)
      end

      should("ignore pool metatags in searches") do
        reset_post_index
        posts = create_list(:post, 2)
        get_auth(posts_path(tags: "pool:#{@pool.id}", format: :json), @user)

        assert_response(:success)
        assert_equal(posts.map(&:id).sort, response.parsed_body.pluck("id").sort)
        assert_not(response.parsed_body.first.key?("pools"))
      end

      should("refuse pool metatags when changing posts") do
        owner = create(:owner_user)
        new_owner = create(:user)
        post_auth(admin_reowner_path, owner, params: { reowner: { old_owner: @post.uploader.name, new_owner: new_owner.name, search: "pool:#{@pool.id}" } })

        assert_response(:unprocessable_entity)
        assert_not_equal(new_owner.id, @post.reload.uploader_id)

        post_auth(admin_stuck_dnp_path, owner, params: { stuck_dnp: { query: "pool:#{@pool.id}" } })

        assert_response(:unprocessable_entity)

        stub_admin_config(:enable_takedowns, true)
        takedown = create(:takedown)
        post_auth(add_by_tags_takedown_path(takedown), owner, params: { post_tags: "pool:#{@pool.id}", format: :json })

        assert_response(:unprocessable_entity)
        assert_empty(takedown.reload.post_array)
      end

      should("hide pools from the stats, exports, dtext links, and reports") do
        stub_admin_config(:enable_db_exports, true)
        create(:db_export, name: "pools")
        create(:db_export, name: "tags")
        @pool.update_with!(@user, description: "[[test]]")
        StatsUpdater.stubs(:get).returns(StatsUpdater.run!.as_json)

        get_auth(stats_path(format: :json), @user)

        assert_response(:success)
        assert_not(response.parsed_body.key?("total_pools"))

        get_auth(stats_path, @user)

        assert_response(:success)

        get_auth(db_exports_path(format: :json), @user)

        assert_response(:success)
        assert_includes(response.body, "tags")
        assert_not_includes(response.body, "pools")

        get_auth(dtext_links_path(format: :json), @mod)

        assert_response(:success)
        assert_equal(1, DtextLink.pool.count)
        assert_not_includes(response.body, "Pool")

        get_auth(new_ticket_path(ticket: { model_type: "Pool", model_id: @pool.id }), @user)

        assert_response(:forbidden)
      end
    end
  end
end
