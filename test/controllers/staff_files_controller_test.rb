# frozen_string_literal: true

require("test_helper")

class StaffFilesControllerTest < ActionDispatch::IntegrationTest
  context("The staff files controller") do
    setup do
      @janitor = create(:janitor_user)
      @admin = create(:admin_user)
      @staff_file = create(:staff_file, creator: @janitor, description: "spam evidence")
    end

    context("index action") do
      should("render") do
        get_auth(staff_files_path, @janitor)

        assert_response(:success)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get(staff_files_path)
          access.gte(User::Levels::JANITOR).json.get(staff_files_path)
        end
      end

      context("search parameters") do
        subject { staff_files_path }
        setup { @search_user = @janitor }

        asserts do
          search(:title, "test*").records { [@staff_file] }.user { @search_user }
          search(:original_filename, "test.jpg").records { [@staff_file] }.user { @search_user }
          search(:description_matches, "evidence").records { [@staff_file] }.user { @search_user }
          search(:file_ext, "jpg").records { [@staff_file] }.user { @search_user }
          search(:creator_id).value { @janitor.id }.records { [@staff_file] }.user { @search_user }
          search(:creator_name).value { @janitor.name }.records { [@staff_file] }.user { @search_user }
          search.shared.records { [@staff_file] }.user { @search_user }
        end
      end
    end

    context("show action") do
      should("render") do
        get_auth(staff_file_path(@staff_file), @janitor)

        assert_response(:success)
        assert_select(".staff-file-preview img")
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get { staff_file_path(@staff_file) }
          access.gte(User::Levels::JANITOR).json.get { staff_file_path(@staff_file) }
        end
      end
    end

    context("new action") do
      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).get(new_staff_file_path)
        end
      end
    end

    context("edit action") do
      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).get { edit_staff_file_path(@staff_file) }
        end
      end

      should("be allowed for the uploader") do
        get_auth(edit_staff_file_path(@staff_file), @janitor)

        assert_response(:success)
      end
    end

    context("create action") do
      should("work") do
        @staff_file.destroy_with(@admin)
        assert_difference(-> { StaffFile.count }, 1) do
          post_auth(staff_files_path, @janitor, params: { staff_file: { file: fixture_file_upload("test.jpg"), title: "Evidence" } })
        end

        assert_redirected_to(staff_file_path(StaffFile.last))
        assert_equal(%w[Evidence test.jpg], StaffFile.last.slice(:title, :original_filename).values)
      end

      should("show errors for a duplicate") do
        post_auth(staff_files_path, @janitor, params: { staff_file: { file: fixture_file_upload("test.jpg") }, format: :json })

        assert_response(:unprocessable_entity)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::JANITOR).post(staff_files_path).params { { staff_file: { file: fixture_file_upload("test.png") } } }.success(:redirect)
        end
      end
    end

    context("update action") do
      should("work") do
        put_auth(staff_file_path(@staff_file), @janitor, params: { staff_file: { title: "xxx" } })

        assert_redirected_to(staff_file_path(@staff_file))
        assert_equal("xxx", @staff_file.reload.title)
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).put { staff_file_path(@staff_file) }.params { { staff_file: { title: SecureRandom.hex(6) } } }.success(:redirect)
        end
      end
    end

    context("destroy action") do
      should("work for the uploader") do
        delete_auth(staff_file_path(@staff_file), @janitor)

        assert_redirected_to(staff_files_path)
        assert_not(StaffFile.exists?(@staff_file.id))
      end

      context("access control") do
        asserts do
          access.gte(User::Levels::ADMIN).delete { staff_file_path(@staff_file) }.success(:redirect)
        end
      end
    end
  end
end
