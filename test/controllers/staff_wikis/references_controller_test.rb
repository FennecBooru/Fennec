# frozen_string_literal: true

require("test_helper")

module StaffWikis
  class ReferencesControllerTest < ActionDispatch::IntegrationTest
    context("The staff wiki references controller") do
      setup do
        @janitor = create(:janitor_user)
        @user = create(:user)
        @staff_wiki = create(:staff_wiki, creator: @janitor)
      end

      context("create action") do
        should("work") do
          post_auth(staff_wiki_references_path(@staff_wiki), @janitor, params: { staff_wiki_ref: { related_type: "User", related_id: @user.id } })

          assert_redirected_to(staff_wiki_path(@staff_wiki))
          assert_equal([@user], @staff_wiki.references.map(&:related))
        end

        should("not add a reference to something that doesn't exist") do
          post_auth(staff_wiki_references_path(@staff_wiki), @janitor, params: { staff_wiki_ref: { related_type: "User", related_id: 0 }, format: :json })

          assert_response(:unprocessable_entity)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::JANITOR).post { staff_wiki_references_path(@staff_wiki) }.params { { staff_wiki_ref: { related_type: "User", related_id: @user.id } } }.success(:redirect)
            access.gte(User::Levels::JANITOR).json.post { staff_wiki_references_path(@staff_wiki) }.params { { staff_wiki_ref: { related_type: "User", related_id: @user.id } } }.success(:created)
          end
        end
      end

      context("bulk_create action") do
        should("add the links that can be found") do
          other = create(:staff_wiki)
          @staff_wiki.references.create!(related: other)
          urls = "http://localhost/users/#{@user.id}\n/staff_wiki/#{other.id} /users/nobody_has_this_name"
          post_auth(bulk_create_staff_wiki_references_path(@staff_wiki), @janitor, params: { urls: urls })

          assert_redirected_to(staff_wiki_path(@staff_wiki))
          assert_equal("Added 1 reference; 1 already existed; 1 couldn't be found: /users/nobody_has_this_name", flash[:notice])
          assert_equal([other, @user], @staff_wiki.references.order(:id).map(&:related))
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::JANITOR).post { bulk_create_staff_wiki_references_path(@staff_wiki) }.params { { urls: "/users/#{@user.id}" } }.success(:redirect)
          end
        end
      end

      context("destroy action") do
        setup do
          @reference = @staff_wiki.references.create!(related: @user)
        end

        should("work") do
          delete_auth(staff_wiki_reference_path(@staff_wiki, @reference), @janitor)

          assert_redirected_to(staff_wiki_path(@staff_wiki))
          assert_empty(@staff_wiki.references.reload)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::JANITOR).delete { staff_wiki_reference_path(@staff_wiki, @reference) }.success(:redirect)
            access.gte(User::Levels::JANITOR).json.delete { staff_wiki_reference_path(@staff_wiki, @reference) }.success(:no_content)
          end
        end
      end
    end
  end
end
