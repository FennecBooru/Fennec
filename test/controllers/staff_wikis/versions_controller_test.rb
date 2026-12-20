# frozen_string_literal: true

require("test_helper")

module StaffWikis
  class VersionsControllerTest < ActionDispatch::IntegrationTest
    context("The staff wiki versions controller") do
      setup do
        @janitor = create(:janitor_user)
        @staff_wiki = create(:staff_wiki, creator: @janitor)
        @staff_wiki.update_with!(@janitor, body: "1 2")
      end

      context("index action") do
        should("render the list of a page") do
          get_auth(staff_wiki_versions_path(search: { staff_wiki_id: @staff_wiki.id }), @janitor)

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::JANITOR).get(staff_wiki_versions_path)
            access.gte(User::Levels::JANITOR).json.get(staff_wiki_versions_path)
          end
        end

        context("search parameters") do
          subject { staff_wiki_versions_path }
          setup do
            @search_user = create(:janitor_user)
            StaffWikiVersion.delete_all
            @admin = create(:admin_user)
            @updater = create(:janitor_user)
            @staff_wiki = create(:staff_wiki, creator: @updater, updater_ip_addr: "127.0.0.2", title: "foo", body: "bar")
            @version = @staff_wiki.versions.first
          end

          asserts do
            search(:staff_wiki_id).value { @staff_wiki.id }.records { [@version] }.user { @search_user }
            search(:title, "foo").records { [@version] }.user { @search_user }
            search(:body, "bar").records { [@version] }.user { @search_user }
            search(:updater_id).value { @updater.id }.records { [@version] }.user { @search_user }
            search(:updater_name).value { @updater.name }.records { [@version] }.user { @search_user }
            search(:ip_addr, "127.0.0.2").records { [@version] }.user { @admin }
            search.shared.records { [@version] }.user { @search_user }
          end
        end
      end

      context("show action") do
        context("access control") do
          asserts do
            access.gte(User::Levels::JANITOR).get { staff_wiki_version_path(@staff_wiki.versions.first) }
            access.gte(User::Levels::JANITOR).json.get { staff_wiki_version_path(@staff_wiki.versions.first) }
          end
        end
      end

      context("diff action") do
        should("render") do
          get_auth(diff_staff_wiki_versions_path, @janitor, params: { otherpage: @staff_wiki.versions.first.id, thispage: @staff_wiki.versions.last.id })

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::JANITOR).get(diff_staff_wiki_versions_path).params { { otherpage: @staff_wiki.versions.first.id, thispage: @staff_wiki.versions.last.id } }
          end
        end
      end
    end
  end
end
