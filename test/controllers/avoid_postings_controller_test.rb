# frozen_string_literal: true

require("test_helper")

class AvoidPostingsControllerTest < ActionDispatch::IntegrationTest
  context("The avoid postings controller") do
    setup do
      @user = create(:user)
      @owner_user = create(:owner_user)

      @avoid_posting = create(:avoid_posting)
      @artist = @avoid_posting.artist
    end

    context("index action") do
      should("render") do
        get_auth(avoid_postings_path, @user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get(avoid_postings_path)
        end
      end
      context("search parameters") do
        subject { avoid_postings_path }
        setup do
          AvoidPostingVersion.delete_all
          AvoidPosting.delete_all
          @user = create(:user)
          @updater = create(:user)
          @artist = create(:artist, name: "foo", creator: @user)
          @janitor = create(:janitor_user)
          @admin = create(:admin_user)
          @avoid_posting = create(:avoid_posting, is_active: true, details: "bar", staff_notes: "baz", artist: @artist, creator: @user, creator_ip_addr: "127.0.0.2", updater: @updater, updater_ip_addr: "127.0.0.3")
        end

        asserts do
          search(:is_active, "true").records { [@avoid_posting] }.same_query
          search(:tag_id).value { @avoid_posting.tag_id }.records { [@avoid_posting] }
          search(:tag_name, "foo").records { [@avoid_posting] }
          search(:category_id).value { TagCategory.artist }.records { [@avoid_posting] }
          search(:artist_name, "foo").records { [@avoid_posting] }
          search(:details, "bar").records { [@avoid_posting] }
          search(:staff_notes, "baz").records { [@avoid_posting] }.user { @janitor }
          search(:ip_addr, "127.0.0.2").records { [@avoid_posting] }.user { @admin }
          search(:updater_ip_addr, "127.0.0.3").records { [@avoid_posting] }.user { @admin }
          search(:creator_id).value { @user.id }.records { [@avoid_posting] }
          search(:creator_name).value { @user.name }.records { [@avoid_posting] }
          search(:updater_id).value { @updater.id }.records { [@avoid_posting] }
          search(:updater_name).value { @updater.name }.records { [@avoid_posting] }
          search.shared.records { [@avoid_posting] }
        end
      end
    end

    context("show action") do
      should("render") do
        get_auth(avoid_posting_path(@avoid_posting), @user)

        assert_response(:success)
      end

      should("render (by name)") do
        get_auth(avoid_posting_path(id: @avoid_posting.tag_name), @user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ANONYMOUS).get { avoid_posting_path(@avoid_posting) }
        end
      end
    end

    context("edit action") do
      should("render") do
        get_auth(edit_avoid_posting_path(@avoid_posting), @owner_user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::OWNER).get { edit_avoid_posting_path(@avoid_posting) }
        end
      end
    end

    context("new action") do
      should("render") do
        get_auth(new_avoid_posting_path, @owner_user)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::OWNER).get(new_avoid_posting_path)
        end
      end
    end

    context("create action") do
      should("work and create artist") do
        assert_difference(%w[AvoidPosting.count AvoidPostingVersion.count Artist.count], 1) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { artist_attributes: { name: "another_artist" } } })
        end

        artist = Artist.find_by(name: "another_artist")

        assert_not_nil(artist)
        avoid_posting = AvoidPosting.find_by(tag: artist.tag)

        assert_not_nil(avoid_posting)
        assert_redirected_to(avoid_posting_path(avoid_posting))
      end

      should("work with existing artist") do
        @artist = create(:artist)
        assert_difference(%w[AvoidPosting.count AvoidPostingVersion.count], 1) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { artist_attributes: { name: @artist.name } } })
        end

        avoid_posting = AvoidPosting.find_by(tag: @artist.tag)

        assert_not_nil(avoid_posting)
        assert_redirected_to(avoid_posting_path(avoid_posting))
      end

      should("merge other_names if already set") do
        @artist = create(:artist, other_names: %w[test1 test2])
        assert_difference(%w[AvoidPosting.count AvoidPostingVersion.count], 1) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { artist_attributes: { name: @artist.name, other_names_string: "test2 test3" } } })
        end

        @artist.reload
        avoid_posting = AvoidPosting.find_by(tag: @artist.tag)

        assert_not_nil(avoid_posting)
        assert_equal(%w[test1 test2 test3], @artist.other_names)
        assert_redirected_to(avoid_posting_path(avoid_posting))
      end

      should("reject linked_user_id if already set") do
        @artist = create(:artist, linked_user: @owner_user)
        assert_difference(%w[AvoidPosting.count AvoidPostingVersion.count], 1) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { artist_attributes: { name: @artist.name, linked_user_id: create(:user).id } } })
        end

        @artist.reload
        avoid_posting = AvoidPosting.find_by(tag: @artist.tag)

        assert_not_nil(avoid_posting)
        assert_equal(@owner_user, @artist.linked_user)
        assert_redirected_to(avoid_posting_path(avoid_posting))
      end

      should("not override existing artist properties with empty fields") do
        @artist = create(:artist, other_names: %w[test1 test2], linked_user: @owner_user)
        assert_difference(%w[AvoidPosting.count AvoidPostingVersion.count], 1) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { artist_attributes: { name: @artist.name, other_names: [], other_names_string: "", linked_user_id: "" } } })

          assert_response(:redirect)
        end

        @artist.reload
        avoid_posting = AvoidPosting.find_by(tag: @artist.tag)

        assert_not_nil(avoid_posting)
        assert_equal(%w[test1 test2], @artist.other_names)
        assert_equal(@owner_user, @artist.linked_user)
        assert_redirected_to(avoid_posting_path(avoid_posting))
      end

      should("work with a new character tag") do
        assert_difference(%w[AvoidPosting.count Tag.count], 1) do
          assert_no_difference("Artist.count") do
            post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { tag_name: "new_character", category: "character", details: "test" } })
          end
        end

        avoid_posting = AvoidPosting.last

        assert_equal("new_character", avoid_posting.tag_name)
        assert_equal(TagCategory.character, avoid_posting.tag.category_id)
        assert_not(avoid_posting.artist?)
        assert_redirected_to(avoid_posting_path(avoid_posting))
      end

      should("work with an existing character tag") do
        tag = create(:character_tag)
        assert_difference("AvoidPosting.count", 1) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { tag_name: tag.name, category: "artist" } })
        end

        assert_equal(tag, AvoidPosting.last.tag)
        assert_equal(TagCategory.character, tag.reload.category_id)
      end

      should("not work for a category that isn't enabled") do
        tag = create(:tag)
        assert_no_difference(%w[AvoidPosting.count Tag.count]) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { tag_name: tag.name } })
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { tag_name: "new_general_tag", category: "general" } })
        end
      end

      should("not create a tag when invalid") do
        stub_admin_config(:avoid_posting_categories, "character")
        assert_no_difference(%w[AvoidPosting.count Tag.count Artist.count]) do
          post_auth(avoid_postings_path, @owner_user, params: { avoid_posting: { artist_attributes: { name: "invalid_artist" } } })
        end
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::OWNER).post(avoid_postings_path).params { { avoid_posting: { artist_attributes: { name: SecureRandom.hex(6) } } } }.success(:redirect)
          access.gte(User::Levels::OWNER).json.post(avoid_postings_path).params { { avoid_posting: { artist_attributes: { name: SecureRandom.hex(6) } } } }
        end
      end
    end

    context("update action") do
      should("work") do
        assert_difference(%w[ModAction.count AvoidPostingVersion.count], 1) do
          put_auth(avoid_posting_path(@avoid_posting), @owner_user, params: { avoid_posting: { details: "test" } })
        end

        assert_redirected_to(avoid_posting_path(@avoid_posting))
        assert_equal("avoid_posting_update", ModAction.last.action)
        assert_equal("test", @avoid_posting.reload.details)
      end

      should("work with nested attributes") do
        assert_difference({ "ModAction.count" => 1, "AvoidPostingVersion.count" => 0 }) do
          put_auth(avoid_posting_path(@avoid_posting), @owner_user, params: { avoid_posting: { artist_attributes: { id: @avoid_posting.artist.id, name: "foobar" } } })
        end

        assert_redirected_to(avoid_posting_path(@avoid_posting))
        assert_equal("artist_rename", ModAction.last.action)
        assert_equal("foobar", @avoid_posting.reload.tag_name)
        assert_equal("foobar", @avoid_posting.artist.name)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::OWNER).put { avoid_posting_path(@avoid_posting) }.params({ avoid_posting: { details: "test" } }).success(:redirect)
          access.gte(User::Levels::OWNER).json.put { avoid_posting_path(@avoid_posting) }.params({ avoid_posting: { details: "test" } })
        end
      end
    end

    context("delete action") do
      should("work") do
        assert_difference(%w[ModAction.count AvoidPostingVersion.count], 1) do
          put_auth(delete_avoid_posting_path(@avoid_posting), @owner_user)
        end

        assert_not(@avoid_posting.reload.is_active?)
        assert_equal("avoid_posting_delete", ModAction.last.action)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::OWNER).put { delete_avoid_posting_path(@avoid_posting) }.success(:redirect)
          access.gte(User::Levels::OWNER).json.put { delete_avoid_posting_path(@avoid_posting) }
        end
      end
    end

    context("undelete action") do
      should("work") do
        @avoid_posting.update_column(:is_active, false)

        assert_difference(%w[ModAction.count AvoidPostingVersion.count], 1) do
          put_auth(undelete_avoid_posting_path(@avoid_posting), @owner_user)
        end

        assert_predicate(@avoid_posting.reload, :is_active?)
        assert_equal("avoid_posting_undelete", ModAction.last.action)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::OWNER).put { undelete_avoid_posting_path(@avoid_posting) }.success(:redirect)
          access.gte(User::Levels::OWNER).json.put { undelete_avoid_posting_path(@avoid_posting) }
        end
      end
    end

    context("destroy action") do
      should("work") do
        assert_difference({ "ModAction.count" => 1, "AvoidPosting.count" => -1 }) do
          delete_auth(avoid_posting_path(@avoid_posting), @owner_user)
        end

        assert_nil(AvoidPosting.find_by(id: @avoid_posting.id))
        assert_equal("avoid_posting_destroy", ModAction.last.action)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::OWNER).delete { avoid_posting_path(create(:avoid_posting)) }.success(:redirect)
          access.gte(User::Levels::OWNER).json.delete { avoid_posting_path(create(:avoid_posting)) }.success(:no_content)
        end
      end
    end

    context("with a character entry") do
      setup do
        @character_entry = create(:character_avoid_posting, details: "character details")
        @post = create(:post, tag_string: "#{@character_entry.tag_name} #{@artist.name}", is_pending: true)
      end

      should("be enforced") do
        assert_equal([@avoid_posting, @character_entry].sort_by(&:tag_name), @post.avoid_postings.to_a)
        assert_predicate(@character_entry.tag, :is_dnp?)
      end

      should("show on the post and the list") do
        get_auth(post_path(@post), @user)

        assert_select("#avoid-posting-notice li", count: 2)

        get_auth(avoid_posting_static_path, @user)

        assert_response(:success)
        assert_match(/character details/, response.body)
      end

      should("not be enforced when its category is removed from the config") do
        stub_admin_config(:avoid_posting_categories, "artist")

        assert_equal([@avoid_posting], @post.avoid_postings.to_a)
        assert_not(@character_entry.enforced?)
        assert_not(@character_entry.tag.is_dnp?)
      end

      should("stop non-staff from changing the tag's category") do
        tag = @character_entry.tag
        tag.update(category_id: TagCategory.general, updater: create(:janitor_user))

        assert_equal(["Category cannot be changed while the tag is on the avoid posting list"], tag.errors.full_messages)
        tag.reload.update(category_id: TagCategory.general, updater: @owner_user)

        assert_equal(TagCategory.general, tag.reload.category_id)
      end
    end

    context("when disabled") do
      setup do
        AdminConfig.any_instance.stubs(:enable_avoid_posting).returns(false)
      end

      should("not be available") do
        assert_feature_unavailable([avoid_postings_path, avoid_posting_path(@avoid_posting), avoid_posting_versions_path], as: @owner_user)
      end

      should("hide the list from non-staff") do
        get_auth(avoid_posting_static_path, @user)

        assert_response(:not_found)
      end

      should("not treat the artist as dnp") do
        assert_not(@artist.reload.is_dnp?)
        assert_predicate(@artist, :has_any_dnp?)

        post = create(:post, tag_string: @artist.name)

        assert_empty(post.avoid_postings)
        get_auth(artist_path(@artist), @user)

        assert_select("#avoid-posting", count: 0)
      end
    end
  end
end
