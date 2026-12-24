# frozen_string_literal: true

require("test_helper")

class PostsControllerTest < ActionDispatch::IntegrationTest
  context("The posts controller") do
    setup do
      @admin = create(:admin_user)
      @user = create(:user, created_at: 1.month.ago)
      @post = create(:post, tag_string: "aaaa")
    end

    context("index action") do
      should("render") do
        get(posts_path)

        assert_response(:success)
      end

      context("with a blacklist") do
        should("hide matching posts without loading their images") do
          @user.update!(blacklisted_tags: "aaaa")
          with_sql_search { get_auth(posts_path, @user) }

          assert_response(:success)
          assert_select("#post_#{@post.id}.blacklisted[data-blacklist='0']")
          assert_select("#post_#{@post.id} img[src^='data:'][data-src]")
        end

        should("leave posts visible when their filters are disabled") do
          @user.update!(blacklisted_tags: "aaaa")
          cookies[PostBlacklist::DISABLED_COOKIE] = PostBlacklist.new("aaaa", @user).lines.first.key
          with_sql_search { get_auth(posts_path, @user) }

          assert_select("#post_#{@post.id}.filter-matches[data-blacklist='0']")
          assert_select("#post_#{@post.id}.blacklisted", count: 0)
        end

        should("use the anonymous blacklist cookie") do
          cookies[PostBlacklist::ANONYMOUS_COOKIE] = "aaaa"
          with_sql_search { get(posts_path) }

          assert_select("#post_#{@post.id}.blacklisted")
        end
      end

      context("with a search") do
        should("render") do
          get(posts_path, params: { tags: "aaaa" })

          assert_response(:success)
        end

        should("reject an anonymous search over the hard tag limit before it reaches TagQuery") do
          stub_admin_config(:anonymous_hard_tag_limit, 2)
          TagQuery.expects(:new).never

          get(posts_path, params: { tags: "a b c" })

          assert_response(:unprocessable_content)
        end

        should("not apply the anonymous hard tag limit to logged-in users") do
          stub_admin_config(:anonymous_hard_tag_limit, 2)

          get_auth(posts_path, @user, params: { tags: "a b c" })

          assert_response(:success)
        end
      end
    end

    context("search action") do
      should("render") do
        get(search_posts_path)

        assert_response(:success)
      end

      should("render when pre-filling from an existing tags param") do
        get(search_posts_path, params: { tags: "rating:s solo" })

        assert_response(:success)
      end

      should("redirect to the index with the constructed tags string on submit") do
        post(search_posts_path, params: { search: { general_tags: "solo", rating: "s" } })

        assert_redirected_to(posts_path(tags: "solo rating:s"))
      end

      should("build a {} character group from a form submission on submit") do
        post(search_posts_path, params: { search: { character_groups: { "0" => { tags: ["fluffy_(oc)", "blue_eyes"], mode: "must" } } } })

        assert_redirected_to(posts_path(tags: "{fluffy_(oc) blue_eyes}"))
      end

      should("build a () tag group from a form submission on submit") do
        post(search_posts_path, params: { search: { bool_groups: { "0" => { tags: "male duo", mode: "must_not" } } } })

        assert_redirected_to(posts_path(tags: "-(male duo)"))
      end

      should("build a () tag group whose tags arrive as the one-element array a real [] field name submits") do
        # The builder's hidden input is named "search[bool_groups][0][tags][]" - a real browser
        # form submits that as an array, not the plain string a script might pass directly.
        post(search_posts_path, params: { search: { bool_groups: { "0" => { tags: ["rating:s solo"], mode: "must" } } } })

        assert_redirected_to(posts_path(tags: "(rating:s solo)"))
      end

      should("negate a field according to its _mode param") do
        post(search_posts_path, params: { search: { score: ">100", score_mode: "must_not" } })

        assert_redirected_to(posts_path(tags: "-score:>100"))
      end

      context("as json") do
        should("respond to GET with the parsed search form") do
          get(search_posts_path(format: :json), params: { tags: "rating:s -score:>100 solo" })

          assert_response(:success)
          json = response.parsed_body

          assert_equal("solo", json["general_tags"])
          assert_empty(json["character_groups"])
          assert_equal({ "value" => "s", "mode" => "must" }, json["fields"]["rating"])
          assert_equal({ "value" => ">100", "mode" => "must_not" }, json["fields"]["score"])
        end

        should("include a parsed () tag group in the json response") do
          get(search_posts_path(format: :json), params: { tags: "solo -( male duo )" })

          json = response.parsed_body

          assert_equal([{ "tags" => "male duo", "mode" => "must_not", "fields" => {} }], json["bool_groups"])
        end

        should("include a () tag group's own extracted metatag fields in the json response") do
          get(search_posts_path(format: :json), params: { tags: "solo -( male chartags:>0 )" })

          json = response.parsed_body

          assert_equal([{ "tags" => "male", "mode" => "must_not", "fields" => { "chartags" => { "value" => ">0", "mode" => "must" } } }], json["bool_groups"])
        end

        should("merge a field given more than once into one array-valued entry") do
          get(search_posts_path(format: :json), params: { tags: "locked:rating -locked:status" })

          json = response.parsed_body

          assert_equal({ "value" => %w[rating status], "mode" => %w[must must_not] }, json["fields"]["locked"])
        end

        should("omit mode for a field with no mode recorded") do
          get(search_posts_path(format: :json), params: { tags: "order:score" })

          json = response.parsed_body

          assert_equal({ "value" => "score" }, json["fields"]["order"])
        end

        should("respond to GET with an empty form when there's no tags param") do
          get(search_posts_path(format: :json))

          assert_response(:success)
          json = response.parsed_body

          assert_equal("", json["general_tags"])
          assert_empty(json["character_groups"])
          assert_empty(json["fields"])
        end

        should("respond to POST with the constructed tags string instead of redirecting") do
          post(search_posts_path(format: :json), params: { search: { general_tags: "solo", rating: "s" } })

          assert_response(:success)
          assert_equal("solo rating:s", response.parsed_body["tags"])
        end

        should("build a {} character group from a form submission on POST") do
          post(search_posts_path(format: :json), params: { search: { character_groups: { "0" => { tags: ["fluffy_(oc)", "blue_eyes"], mode: "must" } } } })

          assert_equal("{fluffy_(oc) blue_eyes}", response.parsed_body["tags"])
        end

        context("with forgery protection enabled") do
          setup do
            ActionController::Base.allow_forgery_protection = true
          end

          teardown do
            ActionController::Base.allow_forgery_protection = false
          end

          should("not require a CSRF token on POST") do
            post(search_posts_path(format: :json), params: { search: { general_tags: "solo" } })

            assert_response(:success)
          end

          should("still require a CSRF token on a POST to the html format") do
            post(search_posts_path, params: { search: { general_tags: "solo" } })

            assert_response(:forbidden)
          end
        end
      end
    end

    context("search_definitions action") do
      should("expose the PostSearch::Fields DSL as json") do
        get(post_search_definitions_posts_path)

        assert_response(:success)
        json = response.parsed_body

        assert_equal(PostSearch::Fields.categories, json["categories"])
        assert_equal(PostSearch::Fields.fields.size, json["fields"].size)
        assert_equal("rating", json["fields"].first["metatag"])
      end
    end

    context("index action") do
      context("with an md5 param") do
        should("render") do
          get(posts_path, params: { md5: @post.md5 })

          assert_redirected_to(@post)
        end

        should("return error on nonexistent md5") do
          get(posts_path(md5: "foo"))

          assert_response(:not_found)
        end
      end

      context("with a random search") do
        should("render") do
          get(posts_path, params: { tags: "order:random" })

          assert_response(:success)

          get(posts_path, params: { random: "1" })

          assert_response(:success)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get(posts_path)
          access.gte(User::Levels::ANONYMOUS).json.get(posts_path)
        end
      end
    end

    context("count action") do
      setup do
        reset_post_index
        [@post, *create_list(:post, 2, tag_string: "bbbb")].each { |post| post.document_store.update_index(refresh: "true") }
      end

      should("count the posts in a search") do
        get(count_posts_path, params: { tags: "bbbb" })

        assert_response(:success)
        assert_equal({ "count" => 2, "capped" => false }, response.parsed_body)
      end

      should("count every post without a search") do
        get(count_posts_path)

        assert_equal(3, response.parsed_body["count"])
      end

      should("stop at the most posts that can be paged through") do
        stub_admin_config(:max_numbered_pages, 1)
        stub_admin_config(:max_per_page, 1)
        get(count_posts_path)

        assert_equal({ "count" => 2, "capped" => true }, response.parsed_body)
      end

      should("ignore a tags param that isn't a string") do
        get(count_posts_path, params: { tags: { a: "b" } })

        assert_equal(3, response.parsed_body["count"])
      end

      should("reject searches with too many tags") do
        stub_admin_config(:anonymous_hard_tag_limit, 2)
        get(count_posts_path, params: { tags: "a b c" })

        assert_response(:unprocessable_content)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).json.get(count_posts_path)
        end
      end
    end

    context("show_seq action") do
      should("render") do
        posts = create_list(:post, 3)

        get(show_seq_post_path(posts[1].id), params: { seq: "prev" })

        assert_response(:success)

        get(show_seq_post_path(posts[1].id), params: { seq: "next" })

        assert_response(:success)
      end

      context("access control") do
        setup { @posts = create_list(:post, 2) }
        asserts do
          access.gte(User::Levels::ANONYMOUS).get { show_seq_post_path(@posts.first) }.params({ seq: "next" })
          access.gte(User::Levels::ANONYMOUS).json.get { show_seq_post_path(@posts.first) }.params({ seq: "next" })
        end
      end
    end

    context("show action") do
      should("render") do
        get(post_path(@post))

        assert_response(:success)
      end

      context("with a json mode or compat") do
        should("categorize tags by default") do
          get(post_path(@post, format: :json))

          assert_response(:success)
          assert_equal(["aaaa"], response.parsed_body["tags"]["general"])
          assert(response.parsed_body.key?("variants"))
        end

        should("list tags without categories for basic") do
          get(post_path(@post, format: :json), params: { mode: "basic" })

          assert_response(:success)
          assert_equal(["aaaa"], response.parsed_body["tags"])
          assert(response.parsed_body.key?("variants"))
        end

        should("use e621's format with compat") do
          get(post_path(@post, format: :json), params: { mode: "basic", compat: "e621" })

          assert_response(:success)
          json = response.parsed_body

          assert_equal(["aaaa"], json["tags"])
          assert_equal(@post.md5, json["files"]["meta"]["md5"])
          assert_equal(@post.file_url(User.anonymous), json["files"]["original"]["url"])
          assert_equal({ "up" => 0, "down" => 0, "total" => 0 }, json["stats"]["score"])
          assert_equal(%w[pending flagged note_locked status_locked rating_locked deleted], json["flags"].keys)
          assert_equal(%w[parent children active_children notes sample], json["has"].keys)
          assert_not(json.key?("variants"))
        end

        should("include video files with compat") do
          post = create(:webm_post)
          get(post_path(post, format: :json), params: { mode: "basic", compat: "e621" })

          assert_response(:success)
          video = response.parsed_body["files"]["video"]

          assert_equal(%w[has original variants samples], video.keys)
          assert_equal(post.file_url(User.anonymous), video["original"]["url"])
          assert_equal(post.find_variant(:original, "mp4").file_url(user: User.anonymous), video["variants"]["mp4"]["url"])
        end

        should("leave out variants that aren't generated yet") do
          post = create(:webm_post)
          asset = post.media_asset.reload
          asset.update_columns(variants_data: asset.variants_data.reject { |v| v["video"] })
          UploadMediaAsset.any_instance.expects(:open_file).never
          get(post_path(post, format: :json))

          assert_response(:success)
          variants = response.parsed_body["variants"]

          assert_predicate(variants, :any?)
          assert(variants.none? { |v| v["video"] })
        end

        should("list tags without categories with compat by default") do
          get(post_path(@post, format: :json), params: { compat: "e621" })

          assert_response(:success)
          assert_equal(["aaaa"], response.parsed_body["tags"])
        end

        should("categorize tags with compat for extended") do
          get(post_path(@post, format: :json), params: { mode: "extended", compat: "e621" })

          assert_response(:success)
          assert_equal(["aaaa"], response.parsed_body["tags"]["general"])
          assert(response.parsed_body.key?("files"))
        end

        should("fall back to extended for an unknown mode") do
          get(post_path(@post, format: :json), params: { mode: "nope" })

          assert_response(:success)
          assert_equal(["aaaa"], response.parsed_body["tags"]["general"])
        end

        should("ignore an unknown compat") do
          get(post_path(@post, format: :json), params: { compat: "nope" })

          assert_response(:success)
          assert(response.parsed_body.key?("variants"))
        end

        should("use the mode for searches") do
          with_sql_search { get(posts_path(format: :json), params: { tags: "aaaa", mode: "basic", compat: "e621" }) }

          assert_response(:success)
          assert_equal([["aaaa"]], response.parsed_body.pluck("tags"))
        end
      end

      should("escape dtext html in post descriptions") do
        @post.update_column(:description, %(<script>alert("xss")</script><img src=x onerror=alert("xss")>))

        get(post_path(@post))

        assert_response(:success)
        assert_includes(@response.body, '&lt;script&gt;alert("xss")&lt;/script&gt;')
        assert_includes(@response.body, '&lt;img src=x onerror=alert("xss")&gt;')
        assert_not_includes(@response.body, "<script>alert(\"xss\")</script>")
        assert_not_includes(@response.body, %{<img src=x onerror=alert("xss")>})
      end

      should("show the deletion, and the flags to staff, once a flagged post is deleted") do
        create(:post_flag, post: @post)
        @post.reload.delete!(@admin, "test")
        get_auth(post_path(@post), @user)

        assert_select(".notice-flagged", 0)
        assert_select(".notice-deleted li", 1)
        assert_select(".notice-deleted li", text: /\[DELETION\]\s+test/)
        get_auth(post_path(@post), @admin)

        assert_select(".notice-deleted li", 2)
        assert_select(".notice-deleted li", text: /\[FLAG\]/, count: 1)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get { post_path(@post) }
          access.gte(User::Levels::ANONYMOUS).json.get { post_path(@post) }
        end
      end
    end

    context("update action") do
      should("work") do
        put_auth(post_path(@post), @user, params: { post: { tag_string: "bbb" } })

        assert_redirected_to(post_path(@post))

        @post.reload

        assert_equal("bbb", @post.tag_string)
      end

      should("ignore restricted params") do
        put_auth(post_path(@post), @user, params: { post: { last_noted_at: 1.minute.ago } })

        assert_nil(@post.reload.last_noted_at)
      end

      should("generate the correct thumbnail") do
        post = create(:webm_upload, uploader: @admin).post

        assert_equal("77ecd5e8577a03090d3864d348d7020b", Digest::MD5.file(post.reload.preview_file_path).hexdigest)
        assert_difference("PostEvent.count", 1) do
          assert_enqueued_jobs(1, only: UploadMediaAssetImageVariantsJob) do
            put_auth(post_path(post), @admin, params: { post: { thumbnail_frame: 5 }, format: :json })
          end
        end
        assert_response(:success)
        perform_enqueued_jobs(only: UploadMediaAssetImageVariantsJob)

        assert_equal("79bb226d5656a47979fdcb94a5feb16a", Digest::MD5.file(post.reload.preview_file_path).hexdigest)
      end

      should("not allow setting thumbnail_frame on posts where framecount=0") do
        @post.media_asset.update_column(:framecount, 0)
        put_auth(post_path(@post), @admin, params: { post: { thumbnail_frame: 1 }, format: :json })

        assert_response(:unprocessable_entity)
        assert_same_elements(["Thumbnail frame cannot be used on posts without a framecount"], @response.parsed_body[:message]&.split("; "))
      end

      should("not allow setting thumbnail_frame greater than framecount") do
        @post.media_asset.update_column(:framecount, 10)
        put_auth(post_path(@post), @admin, params: { post: { thumbnail_frame: 11 }, format: :json })

        assert_response(:unprocessable_entity)
        assert_same_elements(["Thumbnail frame must be between 1 and 10"], @response.parsed_body[:message]&.split("; "))
      end

      should("not allow setting thumbnail_frame further than 10% from the start if framecount is greater than 1000") do
        @post.media_asset.update_column(:framecount, 1500)
        put_auth(post_path(@post), @admin, params: { post: { thumbnail_frame: 200 }, format: :json })

        assert_response(:unprocessable_entity)
        assert_same_elements(["Thumbnail frame must be between 1 and 150", "Thumbnail frame must be in first 10% of video"], @response.parsed_body[:message]&.split("; "))
      end

      context("min_edit_level") do
        setup do
          @post.update_column(:min_edit_level, User::Levels::TRUSTED)
        end

        should("prevent edits when the editors level is lower") do
          put_auth(post_path(@post), @user, params: { post: { tag_string: "test" }, format: :json })

          assert_response(:forbidden)
        end

        should("allow edits when the editors level is higher") do
          put_auth(post_path(@post), @admin, params: { post: { tag_string: "test" }, format: :json })

          assert_response(:success)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).put { post_path(@post) }.params({ post: { tag_string: "bbb" } }).success(:redirect)
          access.gte(User::Levels::MEMBER).json.put { post_path(@post) }.params({ post: { tag_string: "bbb" } })
        end
      end
    end

    context("revert action") do
      setup do
        @post.update_with(@user, tag_string: "zzz")
      end

      should("work") do
        @version = @post.versions.first

        assert_equal("aaaa", @version.tags)
        put_auth(revert_post_path(@post), @user, params: { version_id: @version.id })

        assert_redirected_to(post_path(@post))
        @post.reload

        assert_equal("aaaa", @post.tag_string)
      end

      should("not allow reverting to a previous version of another post") do
        @post2 = create(:post, tag_string: "herp")

        put_auth(revert_post_path(@post), @user, params: { version_id: @post2.versions.first.id })
        @post.reload

        assert_not_equal(@post.tag_string, @post2.tag_string)
        assert_response(:missing)
      end

      context("min_edit_level") do
        setup do
          @post.update_column(:min_edit_level, User::Levels::TRUSTED)
        end

        should("prevent edits when the editors level is lower") do
          put_auth(revert_post_path(@post), @user, params: { version_id: @post.versions.first.id, format: :json })

          assert_response(:forbidden)
        end

        should("allow edits when the editors level is higher") do
          put_auth(revert_post_path(@post), @admin, params: { version_id: @post.versions.first.id, format: :json })

          assert_response(:success)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).put { revert_post_path(@post) }.params { { version_id: @post.versions.first.id } }.success(:redirect)
          access.gte(User::Levels::MEMBER).json.put { revert_post_path(@post) }.params { { version_id: @post.versions.first.id } }
        end
      end
    end

    context("delete action") do
      should("render") do
        get_auth(delete_post_path(@post), @admin)

        assert_response(:success)
      end

      should("escape deletion reasons and keep their inputs") do
        parent = create(:post)
        @post.update_columns(parent_id: parent.id)
        create(:post_deletion_reason, reason: "<b>x</b> of %PARENT_ID% & %OTHER_ID%")
        get_auth(delete_post_path(@post), @admin)

        assert_response(:success)
        assert_select("a.delreason-button", text: %r{<b>x</b> of\s+&}) do
          assert_select("b", count: 0)
          assert_select("input[type=text]", count: 2)
          assert_select("input[value='#{parent.id}']", count: 1)
        end
      end

      context("access control") do
        asserts do
          access.levels([User::Levels::JANITOR, User::Levels::ADMIN, User::Levels::OWNER]).get { delete_post_path(@post) }
        end
      end
    end

    context("destroy action") do
      should("work") do
        delete_auth(post_path(@post), @admin, params: { reason: "xxx" })

        assert_predicate(@post.reload, :is_deleted?)
        assert_predicate(@post.uploader.notifications.post_delete, :exists?)
      end

      should("work even if the deleter has flagged the post previously") do
        create(:post_flag, post: @post, reason: "aaa", creator: @user)
        delete_auth(post_path(@post), @admin, params: { reason: "xxx" })

        assert_redirected_to(post_path(@post))
        assert_predicate(@post.reload, :is_deleted?)
      end

      context("access control") do
        setup { create(:post_flag, post: @post) }

        asserts do
          access.levels([User::Levels::JANITOR, User::Levels::ADMIN, User::Levels::OWNER]).delete { post_path(@post) }.success(:redirect)
          access.levels([User::Levels::JANITOR, User::Levels::ADMIN, User::Levels::OWNER]).json.delete { post_path(@post) }
        end
      end
    end

    context("undelete action") do
      should("work") do
        @post.delete!(@user, "test delete")
        assert_difference(-> { PostEvent.count }, 1) do
          put_auth(undelete_post_path(@post), @admin, params: { format: :json })

          assert_response(:success)
        end

        assert_not(@post.reload.is_deleted?)
        assert_predicate(@post.uploader.notifications.post_undelete, :exists?)
      end

      context("access control") do
        setup { @post.delete!(@user, "test delete") }

        asserts do
          access.levels([User::Levels::JANITOR, User::Levels::ADMIN, User::Levels::OWNER]).put { undelete_post_path(@post) }.success(:redirect)
          access.levels([User::Levels::JANITOR, User::Levels::ADMIN, User::Levels::OWNER]).json.put { undelete_post_path(@post) }
        end
      end
    end

    context("finish_in_progress action") do
      setup { @post.update_column(:is_in_progress, true) }

      should("let the uploader finish their own post") do
        assert_difference(-> { PostEvent.count }, 1) do
          put_auth(finish_in_progress_post_path(@post), @post.uploader, params: { format: :json })

          assert_response(:success)
        end

        assert_not(@post.reload.is_in_progress?)
        assert_predicate(@post, :is_pending?)
      end

      should("let a janitor force it into the queue") do
        janitor = create(:janitor_user)
        put_auth(finish_in_progress_post_path(@post), janitor, params: { format: :json })

        assert_response(:success)
        assert_not(@post.reload.is_in_progress?)
      end

      should("not let an unrelated member finish it") do
        put_auth(finish_in_progress_post_path(@post), @user, params: { format: :json })

        assert_response(:forbidden)
        assert_predicate(@post.reload, :is_in_progress?)
      end

      context("that has been replaced") do
        setup do
          member = create(:user, created_at: 2.weeks.ago)
          @post = create(:gif_upload, uploader: member, tag_string: create(:artist_tag).name).post
          @post.update_column(:is_in_progress, true)
          @replacement = create(:png_replacement, creator: member, post: @post)
        end

        should("not mention a replacement before one is approved") do
          get(post_path(@post))

          assert_response(:success)
          assert_not_includes(@response.body, "has been replaced from the original upload")
        end

        should("mention that the post has been replaced once a replacement is approved") do
          @replacement.approve!(@replacement.creator, penalize_current_uploader: false)

          get(post_path(@post))

          assert_response(:success)
          assert_includes(@response.body, "has been replaced from the original upload")
        end
      end
    end

    context("expunge action") do
      should("work") do
        put_auth(expunge_post_path(@post), @admin, params: { format: :json })

        assert_response(:success)
        assert_not(::Post.exists?(@post.id))
        assert_equal("expunged", @post.media_asset.reload.status)
      end

      should("work with reason") do
        put_auth(expunge_post_path(@post), @admin, params: { reason: "test", format: :json })

        assert_response(:success)
        assert_not(::Post.exists?(@post.id))
        assert_equal("test", DestroyedPost.last.reason)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).put { expunge_post_path(@post) }.success(:redirect)
          access.gte(User::Levels::ADMIN).json.put { expunge_post_path(@post) }
        end
      end
    end

    context("add_to_pool action") do
      setup do
        @pool = create(:pool, name: "abc")
      end

      should("add a post to a pool") do
        post_auth(add_to_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })
        @pool.reload

        assert_equal([@post.id], @pool.post_ids)
      end

      should("add a post to a pool once and only once") do
        @pool.add!(@post, @user)
        post_auth(add_to_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })
        @pool.reload

        assert_equal([@post.id], @pool.post_ids)
      end

      should("update the pool's artists") do
        @post.update_with(@user, tag_string: "artist:foo")
        perform_enqueued_jobs(only: UpdatePoolArtistsJob)

        assert_equal([], @pool.artist_names)
        post_auth(add_to_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })
        perform_enqueued_jobs(only: UpdatePoolArtistsJob)

        assert_same_elements(%w[foo], @pool.reload.artist_names)
      end

      context("min_edit_level") do
        setup do
          @post.update_columns(min_edit_level: User::Levels::TRUSTED)
        end

        should("prevent edits when the editors level is lower") do
          post_auth(add_to_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })

          assert_response(:forbidden)
        end

        should("allow edits when the editors level is higher") do
          post_auth(add_to_pool_post_path(@post), @admin, params: { pool_id: @pool.id, format: :json })

          assert_response(:success)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).post { add_to_pool_post_path(@post) }.params { { pool_id: @pool.id } }.success(:redirect)
          access.gte(User::Levels::MEMBER).json.post { add_to_pool_post_path(@post) }.params { { pool_id: @pool.id } }
        end
      end
    end

    context("remove_from_pool action") do
      setup do
        @pool = create(:pool, name: "abc")
        @pool.add!(@post, @user)
      end

      should("remove a post from a pool") do
        post_auth(remove_from_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })
        @pool.reload

        assert_equal([], @pool.post_ids)
      end

      should("do nothing if the post is not a member of the pool") do
        @pool.reload
        @pool.remove!(@post, @user)
        post_auth(remove_from_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })
        @pool.reload

        assert_equal([], @pool.post_ids)
      end

      should("update the pool's artists") do
        @post.update_with(@user, tag_string: "artist:foo")
        perform_enqueued_jobs(only: UpdatePoolArtistsJob)

        assert_same_elements(%w[foo], @pool.reload.artist_names)
        post_auth(remove_from_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })
        perform_enqueued_jobs(only: UpdatePoolArtistsJob)

        assert_equal([], @pool.reload.artist_names)
      end

      context("min_edit_level") do
        setup do
          @post.update_columns(min_edit_level: User::Levels::TRUSTED)
        end

        should("prevent edits when the editors level is lower") do
          post_auth(remove_from_pool_post_path(@post), @user, params: { pool_id: @pool.id, format: :json })

          assert_response(:forbidden)
        end

        should("allow edits when the editors level is higher") do
          post_auth(remove_from_pool_post_path(@post), @admin, params: { pool_id: @pool.id, format: :json })

          assert_response(:success)
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::MEMBER).post { remove_from_pool_post_path(@post) }.params { { pool_id: @pool.id } }.success(:redirect)
          access.gte(User::Levels::MEMBER).json.post { remove_from_pool_post_path(@post) }.params { { pool_id: @pool.id } }
        end
      end
    end

    context("regenerate_audio_track action") do
      setup { @video_post = create(:mp4_post) }

      should("destroy the existing default track and re-enqueue extraction") do
        old_track = create(:audio_track, post: @video_post, creator: @admin, status: "approved", is_default: true)

        assert_enqueued_with(job: AudioTrackExtractionJob, args: [@video_post.upload_media_asset_id]) do
          put_auth(regenerate_audio_track_post_path(@video_post), @admin, params: { format: :json })
        end

        assert_response(:success)
        assert_not(AudioTrack.exists?(old_track.id))
      end

      should("refuse for a non-video post") do
        put_auth(regenerate_audio_track_post_path(@post), @admin, params: { format: :json })

        assert_response(:forbidden)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).put { regenerate_audio_track_post_path(@video_post) }.success(:redirect)
          access.gte(User::Levels::JANITOR).json.put { regenerate_audio_track_post_path(@video_post) }
        end
      end
    end

    context("favorite action") do
      should("favorite the post") do
        assert_difference("Favorite.count", 1) do
          post_auth(favorite_post_path(@post), @user, params: { format: :json })
        end

        assert_response(:success)
        assert(@post.reload.is_favorited?(@user))
      end

      should("also upvote when upvote=true") do
        post_auth(favorite_post_path(@post), @user, params: { upvote: true, format: :json })

        assert_response(:success)
        assert_equal(1, @post.votes.find_by(user: @user)&.score)
      end

      should("render the favorite partial for html requests") do
        post_auth(favorite_post_path(@post), @user)

        assert_response(:success)
        assert_select("form[action='#{unfavorite_post_path(@post)}']")
      end

      should("fail with a 422 when already favorited") do
        create(:favorite, post: @post, user: @user)

        assert_no_difference("Favorite.count") do
          post_auth(favorite_post_path(@post), @user, params: { format: :json })
        end

        assert_response(:unprocessable_content)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).post { favorite_post_path(create(:post)) }.success(:ok)
          access.gte(User::Levels::REJECTED).json.post { favorite_post_path(create(:post)) }
        end
      end
    end

    context("unfavorite action") do
      setup do
        create(:favorite, post: @post, user: @user)
      end

      should("unfavorite the post") do
        assert_difference("Favorite.count", -1) do
          post_auth(unfavorite_post_path(@post), @user, params: { format: :json })
        end

        assert_response(:success)
        assert_not(@post.reload.is_favorited?(@user))
      end

      should("render the favorite partial for html requests") do
        post_auth(unfavorite_post_path(@post), @user)

        assert_response(:success)
        assert_select("form[action='#{favorite_post_path(@post)}']")
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::REJECTED).post { unfavorite_post_path(create(:post)) }.success(:ok)
          access.gte(User::Levels::REJECTED).json.post { unfavorite_post_path(create(:post)) }
        end
      end
    end

    context("uploaders action") do
      should("render") do
        get_auth(uploaders_posts_path, @admin)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get(uploaders_posts_path)
        end
      end
    end
  end
end
