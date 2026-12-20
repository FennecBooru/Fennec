# frozen_string_literal: true

require("test_helper")

class StaffWikisControllerTest < ActionDispatch::IntegrationTest
  context("The staff wikis controller") do
    setup do
      @janitor = create(:janitor_user)
      @admin = create(:admin_user)
      @staff_wiki = create(:staff_wiki, creator: @janitor)
    end

    context("index action") do
      should("render") do
        get_auth(staff_wikis_path, @janitor)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get(staff_wikis_path)
          access.gte(User::Levels::JANITOR).json.get(staff_wikis_path)
        end
      end

      context("search parameters") do
        subject { staff_wikis_path }
        setup do
          @search_user = create(:janitor_user)
          StaffWiki.delete_all
          @creator = create(:janitor_user)
          @editor = create(:moderator_user)
          @staff_wiki = create(:staff_wiki, creator: @creator, creator_ip_addr: "127.0.0.2", title: "Some Title", body: "some body", claimant: @creator)
          @staff_wiki.update_with!(@editor, body: "other body")
        end

        asserts do
          search(:title, "some*").records { [@staff_wiki] }.user { @search_user }
          search(:body_matches, "other body").records { [@staff_wiki] }.user { @search_user }
          search(:creator_id).value { @creator.id }.records { [@staff_wiki] }.user { @search_user }
          search(:creator_name).value { @creator.name }.records { [@staff_wiki] }.user { @search_user }
          search(:updater_id).value { @editor.id }.records { [@staff_wiki] }.user { @search_user }
          search(:claimant_id).value { @creator.id }.records { [@staff_wiki] }.user { @search_user }
          search(:claimant_name).value { @creator.name }.records { [@staff_wiki] }.user { @search_user }
          search(:editor_id).value { @editor.id }.records { [@staff_wiki] }.user { @search_user }
          search(:ip_addr, "127.0.0.2").records { [@staff_wiki] }.user { @admin }
          search.shared.records { [@staff_wiki] }.user { @search_user }
        end
      end
    end

    context("show action") do
      should("render") do
        user = create(:user)
        @staff_wiki.references.create!(related: user)
        other = create(:staff_wiki, title: "Other Page")
        other.references.create!(related: user)
        get_auth(staff_wiki_path(@staff_wiki), @janitor)

        assert_response(:success)
        assert_select("#staff-wiki-references a[href='#{user_path(user)}']")
        assert_select("#staff-wiki-related a", text: "Other Page")
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get { staff_wiki_path(@staff_wiki) }
          access.gte(User::Levels::JANITOR).json.get { staff_wiki_path(@staff_wiki) }
        end
      end
    end

    context("new action") do
      should("render") do
        get_auth(new_staff_wiki_path, @janitor, params: { staff_wiki: { related_type: "User", related_id: @janitor.id, title: "User: x" } })

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get(new_staff_wiki_path)
        end
      end
    end

    context("edit action") do
      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get { edit_staff_wiki_path(@staff_wiki) }
        end
      end
    end

    context("create action") do
      should("work") do
        user = create(:user)
        assert_difference(-> { StaffWiki.count }, 1) do
          post_auth(staff_wikis_path, @janitor, params: { staff_wiki: { title: "Page", body: "text", related_type: "User", related_id: user.id } })
        end

        staff_wiki = StaffWiki.last

        assert_redirected_to(staff_wiki_path(staff_wiki))
        assert_equal([user], staff_wiki.references.map(&:related))
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).post(staff_wikis_path).params { { staff_wiki: { title: SecureRandom.hex(6) } } }.success(:redirect)
          access.gte(User::Levels::JANITOR).json.post(staff_wikis_path).params { { staff_wiki: { title: SecureRandom.hex(6) } } }.success(:created)
        end
      end
    end

    context("update action") do
      should("work") do
        put_auth(staff_wiki_path(@staff_wiki), @admin, params: { staff_wiki: { body: "xxx" } })

        assert_redirected_to(staff_wiki_path(@staff_wiki))
        assert_equal("xxx", @staff_wiki.reload.body)
        assert_equal(@admin, @staff_wiki.updater)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).put { staff_wiki_path(@staff_wiki) }.params { { staff_wiki: { body: SecureRandom.hex(6) } } }.success(:redirect)
          access.gte(User::Levels::JANITOR).json.put { staff_wiki_path(@staff_wiki) }.params { { staff_wiki: { body: SecureRandom.hex(6) } } }.success(:no_content)
        end
      end
    end

    context("destroy action") do
      should("work") do
        @staff_wiki.update_with!(@janitor, body: "xxx")
        delete_auth(staff_wiki_path(@staff_wiki), @admin)

        assert_redirected_to(staff_wikis_path)
        assert_not(StaffWiki.exists?(@staff_wiki.id))
        assert_not(StaffWikiVersion.exists?(staff_wiki_id: @staff_wiki.id))
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).delete { staff_wiki_path(@staff_wiki) }.success(:redirect)
          access.gte(User::Levels::ADMIN).json.delete { staff_wiki_path(@staff_wiki) }.success(:no_content)
        end
      end
    end

    context("revert action") do
      should("work") do
        @staff_wiki.update_with!(@janitor, body: "xxx")
        put_auth(revert_staff_wiki_path(@staff_wiki), @janitor, params: { version_id: @staff_wiki.versions.first.id })

        assert_redirected_to(staff_wiki_path(@staff_wiki))
        assert_equal("body", @staff_wiki.reload.body)
      end

      should("not revert to a version of another page") do
        other = create(:staff_wiki)
        put_auth(revert_staff_wiki_path(@staff_wiki), @janitor, params: { version_id: other.versions.first.id })

        assert_response(:not_found)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).put { revert_staff_wiki_path(@staff_wiki) }.params { { version_id: @staff_wiki.versions.first.id } }.success(:redirect)
        end
      end
    end

    context("claim action") do
      should("work") do
        put_auth(claim_staff_wiki_path(@staff_wiki), @janitor)

        assert_redirected_to(staff_wiki_path(@staff_wiki))
        assert_equal(@janitor, @staff_wiki.reload.claimant)

        put_auth(unclaim_staff_wiki_path(@staff_wiki), @janitor)

        assert_nil(@staff_wiki.reload.claimant)
        assert_equal(1, @staff_wiki.versions.count)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).put { claim_staff_wiki_path(@staff_wiki) }.success(:redirect)
        end
      end

      context("unclaim access control") do
        asserts do
          access.gte(User::Levels::JANITOR).put { unclaim_staff_wiki_path(@staff_wiki) }.success(:redirect)
        end
      end
    end

    context("on user pages") do
      should("show investigations to staff") do
        user = create(:user)
        create(:staff_wiki, title: "Looking Into", related_type: "User", related_id: user.id)
        get_auth(user_path(user), @janitor)

        assert_select(".staff-wiki-investigations a", text: "Looking Into")
        assert_select(".staff-wiki-investigations a", text: "New Investigation")
      end

      should("not show them to others") do
        user = create(:user)
        get_auth(user_path(user), create(:trusted_user))

        assert_select(".staff-wiki-investigations", count: 0)
      end
    end

    context("on artist pages") do
      setup do
        @artist = create(:artist)
        create(:staff_wiki, title: "Looking Into", related_type: "Artist", related_id: @artist.id)
      end

      should("show investigations to staff") do
        get_auth(artist_path(@artist), @janitor)

        assert_select("#staff-wiki-artist-notice a", text: "Looking Into")
        assert_select("a", text: "New Investigation")
      end

      should("not show them to others") do
        get_auth(artist_path(@artist), create(:trusted_user))

        assert_select("#staff-wiki-artist-notice", count: 0)
        assert_select("a", text: "New Investigation", count: 0)
      end
    end
  end
end
