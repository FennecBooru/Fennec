# frozen_string_literal: true

require("test_helper")

class StaffFileMediaAssetTest < ActiveSupport::TestCase
  def upload(name, content)
    file = Tempfile.new(["staff-file", File.extname(name)], binmode: true)
    file.write(content)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, "application/octet-stream", original_filename: name)
  end

  context("A staff file") do
    setup do
      @user = create(:janitor_user)
    end

    should("take images") do
      staff_file = create(:staff_file, creator: @user)

      assert_equal("jpg", staff_file.file_ext)
      assert_equal("test.jpg", staff_file.title)
      assert_predicate(staff_file.staff_file_media_asset, :active?)
      assert_path_exists(staff_file.staff_file_media_asset.file_path)
    end

    should("take text files by their extension") do
      staff_file = StaffFile.create_with!(@user, file: upload("notes.json", %({"a": 1}\n)))

      assert_equal("json", staff_file.file_ext)
      assert_equal("notes.json", staff_file.original_filename)
      assert_equal({}, staff_file.staff_file_media_asset.media_metadata.metadata)
      assert_nil(staff_file.staff_file_media_asset.image_width)
    end

    should("take archives by their contents") do
      staff_file = StaffFile.create_with!(@user, file: upload("archive.zip", "PK\x03\x04".b + ("\x00" * 64).b))

      assert_equal("zip", staff_file.file_ext)
    end

    should("not take binary files named as text") do
      staff_file = StaffFile.create_with(@user, file: upload("notes.txt", ("\x00\x01\x02" * 20).b))

      assert_not(staff_file.persisted?)
      assert_match(%r{application/octet-stream is invalid}, staff_file.errors.full_messages.join)
    end

    should("not take types that aren't in the setting") do
      stub_admin_config(:max_staff_file_sizes, { "txt" => 1 })
      staff_file = StaffFile.create_with(@user, file: upload("notes.csv", "a,b\n1,2\n"))

      assert_not(staff_file.persisted?)
      assert_match(/only txt files are allowed/, staff_file.errors.full_messages.join)
    end

    should("not take files over the size in the setting") do
      stub_admin_config(:max_staff_file_sizes, { "txt" => 1 })
      staff_file = StaffFile.create_with(@user, file: upload("notes.txt", "a" * (1.megabyte + 1)))

      assert_not(staff_file.persisted?)
      assert_match(/too large/, staff_file.errors.full_messages.join)
    end

    should("not take duplicates") do
      create(:staff_file, creator: @user)
      staff_file = build(:staff_file, creator: @user)

      assert_not(staff_file.save)
      assert_match(/duplicate of staff file/, staff_file.errors.full_messages.join)
    end

    should("have a signed url") do
      staff_file = create(:staff_file, creator: @user)

      assert_match(%r{/data/staff_files/#{staff_file.md5}\.jpg\?auth=}, staff_file.file_url(user: @user))
    end

    should("delete its file when deleted") do
      staff_file = create(:staff_file, creator: @user)
      path = staff_file.staff_file_media_asset.file_path
      staff_file.destroy_with(create(:admin_user))

      assert_not(File.exist?(path))
      assert_not(StaffFileMediaAsset.exists?(staff_file.staff_file_media_asset_id))
    end

    should("log to the audit log") do
      staff_file = create(:staff_file, creator: @user)
      staff_file.update_with!(@user, title: "xxx")
      staff_file.destroy_with(@user)

      assert_equal(%w[staff_file_create staff_file_update staff_file_delete], StaffAuditLog.where(action: %w[staff_file_create staff_file_update staff_file_delete]).order(:id).pluck(:action))
    end
  end
end
