# frozen_string_literal: true

require("test_helper")

class MediaAssetTest < ActiveSupport::TestCase
  include(ActiveJob::TestHelper)

  setup do
    @user = create(:user)
  end

  context("A media asset") do
    should("reject an oversized image without decoding it") do
      file = oversized_png
      MediaAsset.expects(:is_corrupt?).never
      asset = build(:upload_media_asset, file: Rack::Test::UploadedFile.new(file.path, "image/png"), file_ext: "png", file_size: 1.kilobyte, image_width: 50_000, image_height: 50_000)
      FileValidator.new(asset, file.path).validate

      assert_match(/image resolution is too large/, asset.errors.full_messages.join)
    end

    should("delete files after 24 hours") do
      assert_enqueued_jobs(1, only: MediaAssetDeleteTempfileJob) do
        @upload = create(:jpg_upload)
      end

      assert_path_exists(@upload.media_asset.tempfile_path)
      perform_enqueued_jobs(only: MediaAssetDeleteTempfileJob)

      assert_not(File.exist?(@upload.media_asset.tempfile_path))
    end

    should("expire after 4 hours") do
      @asset = create(:upload_media_asset)
      travel_to(5.hours.from_now) do
        MediaAsset.prune_expired!
        @asset.reload

        assert_equal("failed", @asset.status)
        assert_equal("expired after 4 hours", @asset.status_message)
      end
    end
  end
end
