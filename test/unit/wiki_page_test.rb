# frozen_string_literal: true

require("test_helper")

class WikiPageTest < ActiveSupport::TestCase
  context("A wiki page") do
    context("that is protected") do
      setup do
        @mod = create(:moderator_user)
        @user = create(:user)
      end

      should("not be editable by a member") do
        @wiki_page = create(:wiki_page, protection_level: User::Levels::JANITOR, creator: @mod)
        @wiki_page.update_with(@user, body: "hello")

        assert_equal(["Is protected and cannot be updated"], @wiki_page.errors.full_messages)
      end

      should("be editable by a moderator") do
        @wiki_page = create(:wiki_page, protection_level: User::Levels::JANITOR, creator: @mod)
        @wiki_page.update_with(@mod, body: "hello")

        assert_equal([], @wiki_page.errors.full_messages)
      end
    end

    context("updated by a moderator") do
      setup do
        @user = create(:moderator_user)
        @wiki_page = create(:wiki_page)
      end

      should("allow the protection_level attribute to be updated") do
        @wiki_page.update_with(@user, protection_level: User::Levels::JANITOR)
        @wiki_page.reload

        assert_equal(User::Levels::JANITOR, @wiki_page.protection_level)
      end
    end

    context("updated by a regular user") do
      setup do
        @user = create(:user)
        @wiki_page = create(:wiki_page, title: "HOT POTATO")
      end

      should("normalize its title") do
        assert_equal("hot_potato", @wiki_page.title)
      end

      should("search by title") do
        assert_equal("hot_potato", WikiPage.titled("hot potato").title)
        assert_nil(WikiPage.titled(nil))
      end

      should("create versions") do
        assert_difference("WikiPageVersion.count") do
          @wiki_page = create(:wiki_page, title: "xxx")
        end

        assert_difference("WikiPageVersion.count") do
          @wiki_page.update_with(@user, title: "yyy")
        end
      end

      should("revert to a prior version") do
        @wiki_page.update_with(@user, title: "yyy")
        version = WikiPageVersion.first
        @wiki_page.revert_to!(version, @user)
        @wiki_page.reload

        assert_equal("hot_potato", @wiki_page.title)
      end

      should("differentiate between updater and creator") do
        another_user = create(:user)
        @wiki_page.update_with(another_user, title: "yyy")
        version = WikiPageVersion.last

        assert_not_equal(@wiki_page.creator_id, version.updater_id)
      end

      should("update its dtext links") do
        @wiki_page.update_with!(@user, body: "[[long hair]]")

        assert_equal(1, @wiki_page.dtext_links.size)
        assert_equal("wiki_link", @wiki_page.dtext_links.first.link_type)
        assert_equal("long_hair", @wiki_page.dtext_links.first.link_target)

        @wiki_page.update_with!(@user, body: "https://www.google.com")

        assert_equal(1, @wiki_page.dtext_links.size)
        assert_equal("external_link", @wiki_page.dtext_links.first.link_type)
        assert_equal("https://www.google.com", @wiki_page.dtext_links.first.link_target)

        @wiki_page.update_with!(@user, body: "nothing")

        assert_equal(0, @wiki_page.dtext_links.size)
      end
    end

    context("with featured posts") do
      setup do
        @user = create(:user)
        @posts = create_list(:post, 2)
        @wiki_page = create(:wiki_page, featured_posts: [@posts.second.id, @posts.first.id])
      end

      should("parse them from a string") do
        @wiki_page.update_with!(@user, featured_posts_string: "#{@posts.first.id}, ##{@posts.second.id}")

        assert_equal(@posts.map(&:id), @wiki_page.reload.featured_posts)
      end

      should("keep their order") do
        assert_equal(@posts.reverse, @wiki_page.featured_post_records)
      end

      should("save them in versions") do
        assert_difference("@wiki_page.versions.count", 1) do
          @wiki_page.update_with!(@user, featured_posts: [@posts.first.id])
        end
        assert_equal([@posts.first.id], @wiki_page.versions.last.featured_posts)
      end

      should("not allow duplicate, nonexistent, or too many posts") do
        @wiki_page.update_with(@user, featured_posts: [@posts.first.id, @posts.first.id])

        assert_equal(["Featured posts cannot have duplicates"], @wiki_page.errors.full_messages)

        @wiki_page.update_with(@user, featured_posts: [0])

        assert_equal(["Featured posts don't exist: 0"], @wiki_page.errors.full_messages)

        stub_admin_config(:wiki_page_max_featured_posts, 1)
        @wiki_page.update_with(@user, featured_posts: @posts.map(&:id))

        assert_equal(["Featured posts cannot have more than 1 post"], @wiki_page.errors.full_messages)
      end

      should("not have expunged posts") do
        @admin = create(:admin_user)
        @wiki_page.update_columns(protection_level: User::Levels::OWNER)
        assert_difference("@wiki_page.versions.count", 1) do
          @posts.first.expunge!(@admin)
        end

        assert_equal([@posts.second.id], @wiki_page.reload.featured_posts)
        version = @wiki_page.versions.last

        assert_equal([@posts.second.id], version.featured_posts)
        assert_equal(@admin.id, version.updater_id)
        assert_equal("Post ##{@posts.first.id} was expunged", version.reason)
      end

      should("still be editable and revertible when one is destroyed") do
        version = @wiki_page.versions.first
        @posts.first.versions.delete_all
        @posts.first.delete
        @wiki_page.update_with(@user, body: "new", featured_posts_string: @wiki_page.featured_posts_string)

        assert_equal([], @wiki_page.errors.full_messages)

        @wiki_page.revert_to!(version, @user)

        assert_equal([@posts.second.id], @wiki_page.reload.featured_posts)
      end
    end

    context("for a help page") do
      setup do
        @janitor = create(:janitor_user)
        @admin = create(:admin_user)
        @help = create(:help_page)
        @wiki = @help.wiki_page
      end

      should("not allow the title to be changed by janitors") do
        @title = @wiki.title
        @wiki.update_with(@janitor, title: "new_title")

        assert_equal(["Title is used as a help page and cannot be changed"], @wiki.errors.full_messages)
        assert_equal(@title, @wiki.reload.title)
        assert_equal(@title, @help.reload.wiki_page_title)
      end

      should("allow the title to be changed by admins") do
        @wiki.update_with(@admin, title: "new_title")

        assert_equal([], @wiki.errors.full_messages)
        assert_equal("new_title", @wiki.reload.title)
        assert_equal("new_title", @help.reload.wiki_page_title)
      end

      should("not allow deleting the wiki page") do
        @wiki.destroy_with(@admin)

        assert_equal(["Wiki page is used by a help page"], @wiki.errors.full_messages)
        assert_not_nil(WikiPage.find_by(id: @wiki.id))
      end
    end

    context("strip_includes") do
      should("remove include lines") do
        assert_equal("Intro\nOutro", WikiPage.strip_includes("Intro\n[include=size_chart]\nOutro"))
      end

      should("remove an include on the last line") do
        assert_equal("Intro\n", WikiPage.strip_includes("Intro\n  [INCLUDE=size_chart]  "))
      end

      should("leave inline includes") do
        assert_equal("Use [include=x] to include", WikiPage.strip_includes("Use [include=x] to include"))
      end

      should("handle nil") do
        assert_equal("", WikiPage.strip_includes(nil))
      end
    end
  end
end
