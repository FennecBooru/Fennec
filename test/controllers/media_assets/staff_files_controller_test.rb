# frozen_string_literal: true

require("test_helper")

module MediaAssets
  class StaffFilesControllerTest < ActionDispatch::IntegrationTest
    context("The staff file media assets controller") do
      setup do
        @staff_file = create(:staff_file)
      end

      context("index action") do
        should("render") do
          get_auth(staff_file_media_assets_path, @staff_file.creator)

          assert_response(:success)
        end

        context("access control") do
          asserts do
            access.gte(User::Levels::JANITOR).get(staff_file_media_assets_path)
            access.gte(User::Levels::JANITOR).json.get(staff_file_media_assets_path)
          end
        end
      end
    end
  end
end
