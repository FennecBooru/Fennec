# frozen_string_literal: true

require("test_helper")

class UploadTest < ActiveSupport::TestCase
  include(ActiveJob::TestHelper)

  def upload_with_file(name)
    create(:upload, uploader: @user, tag_string: "tagme", file: fixture_file_upload(name), upload_media_asset: build(:upload_media_asset, checksum: nil, creator: @user))
  end

  def upload_tagged(*tags)
    create(:jpg_upload, uploader: @user, tag_string: tags.map(&:name).join(" ")).post
  end

  context("An upload") do
    setup do
      @user = create(:user, created_at: 2.weeks.ago)
    end

    context("from a user that is limited") do
      setup do
        User.any_instance.stubs(:upload_limit).returns(0)
        stub_env_config(:disable_throttles, false)
      end

      should("fail creation") do
        @upload = build(:jpg_upload, tag_string: "", uploader: @user)
        @upload.save

        assert_equal(["You have reached your upload limit"], @upload.errors.full_messages)
      end
    end

    context("From a user that has too many pending uploads") do
      setup do
        stub_admin_config(:pending_uploads_limit, 0)
      end

      should("fail creation") do
        @upload = build(:jpg_upload, tag_string: "", uploader: @user)
        @upload.save

        assert_equal(["You have too many pending uploads. Finish or cancel your existing uploads and try again"], @upload.errors.full_messages)
      end
    end

    should("require a checksum if no file or direct_url is provided") do
      @upload = build(:upload, uploader: @user, upload_media_asset: build(:upload_media_asset, checksum: nil, creator: @user))
      @upload.save

      assert_equal(["Checksum is required unless a file or direct_url is supplied"], @upload.errors.full_messages)
    end

    context("with a source containing unicode characters") do
      should("normalize unicode characters in the source field") do
        source1 = "poke\u0301mon" # pokémon (nfd form)
        source2 = "pok\u00e9mon"  # pokémon (nfc form)
        @upload = create(:jpg_upload, source: source1, uploader: @user)

        assert_equal(source2, @upload.post.source)
      end
    end

    context("without a file or a direct url") do
      should("be pending") do
        @upload = create(:upload, file: nil, direct_url: nil, uploader: @user, upload_media_asset: build(:upload_media_asset, creator: @user))

        assert_equal("pending", @upload.status)
      end
    end

    context("with both a file and direct url") do
      should("prefer the file") do
        file = fixture_file_upload("alpha.png")
        create(:upload_whitelist, pattern: "http://example.com/*")
        CloudflareService.stubs(:ips).returns([])
        stub_request(:get, "http://example.com/alpha.png").to_return(status: 200, body: file.read, headers: { "Content-Type" => "image/png" })
        @upload = create(:upload, file: fixture_file_upload("test.jpg"), direct_url: "http://example.com/alpha.png", uploader: @user, upload_media_asset: build(:upload_media_asset, checksum: nil, creator: @user))

        assert_equal("active", @upload.status)
        assert_equal("jpg", @upload.file_ext)
      end
    end

    should("create a post") do
      @upload = create(:jpg_upload, uploader: @user)

      assert_not_nil(@upload.post)
    end

    context("with audio") do
      should("be tagged sound if the audio is audible") do
        assert(upload_with_file("test-300x300-with-audio.mp4").post.has_tag?("sound"))
      end

      should("not be tagged sound if the audio is silent") do
        assert_not(upload_with_file("test-300x300-silent-audio.mp4").post.has_tag?("sound"))
      end

      should("not be tagged sound if the audio is outside the range of hearing") do
        assert_not(upload_with_file("test-300x300-ultrasonic-audio.webm").post.has_tag?("sound"))
      end

      should("be tagged loud_sound_warning if the audio is a jumpscare") do
        post = upload_with_file("test-300x300-jumpscare-audio.mp4").post

        assert(post.has_tag?("sound"))
        assert(post.has_tag?("loud_sound_warning"))
      end

      should("not be tagged loud_sound_warning if the audio is normal") do
        assert_not(upload_with_file("test-300x300-with-audio.mp4").post.has_tag?("loud_sound_warning"))
      end
    end

    context("uploaded as in-progress") do
      should("be in progress if the uploader is permitted") do
        permitted_user = create(:user, created_at: 2.weeks.ago, can_upload_in_progress: true)
        @upload = create(:jpg_upload, uploader: permitted_user, as_in_progress: true, tag_string: create(:artist_tag).name)

        assert_predicate(@upload.post, :is_in_progress?)
        assert_not(@upload.post.is_pending?)
      end

      should("be pending instead if the uploader isn't permitted") do
        @upload = create(:jpg_upload, uploader: @user, as_in_progress: true)

        assert_not(@upload.post.is_in_progress?)
      end
    end

    context("with avoid posting entries") do
      setup do
        @user = create(:user, created_at: 2.weeks.ago, unrestricted_uploads: true)
        @artist = create(:artist, linked_user_id: @user.id)
        create(:avoid_posting, artist: @artist)
      end

      should("not be pending if the uploader is the only linked artist") do
        assert_not(upload_tagged(@artist).is_pending?)
      end

      should("not be pending with other artists that aren't avoid posting") do
        assert_not(upload_tagged(@artist, create(:artist)).is_pending?)
      end

      should("not be pending if every entry is linked to the uploader") do
        other = create(:artist, linked_user_id: @user.id)
        create(:avoid_posting, artist: other)

        assert_not(upload_tagged(@artist, other).is_pending?)
      end

      should("be pending if another entry is linked to someone else") do
        other = create(:artist, linked_user_id: create(:user).id)
        create(:avoid_posting, artist: other)

        assert_predicate(upload_tagged(@artist, other), :is_pending?)
      end

      should("be pending if another entry isn't linked") do
        other = create(:artist)
        create(:avoid_posting, artist: other)

        assert_predicate(upload_tagged(@artist, other), :is_pending?)
      end

      should("be pending if the only entry is linked to someone else") do
        other = create(:artist, linked_user_id: create(:user).id)
        create(:avoid_posting, artist: other)

        assert_predicate(upload_tagged(other), :is_pending?)
      end

      should("be pending if a character entry isn't linked to the uploader") do
        character = create(:character_avoid_posting).tag

        assert_predicate(upload_tagged(@artist, character), :is_pending?)
      end
    end

    context("That is AI") do
      should("be flagged") do
        stub_admin_config(:ai_confidence_threshold, 50)
        stub_admin_config(:flag_ai_posts, true)
        @upload = create(:ai_upload, uploader: @user)
        perform_enqueued_jobs(only: AiCheckJob)
        @post = @upload.post&.reload

        assert_not_nil(@post)
        @flag = @post.flags.by_system.unresolved.first

        assert_not_nil(@flag)
        MediaAsset.is_ai_generated?(@post.file_path) => { score:, reason: }

        assert_equal("AI Score: #{score}\nReason: #{reason}", @flag.note)
      end

      should("not be flagged when flags are disabled") do
        stub_admin_config(:ai_confidence_threshold, 50)
        stub_admin_config(:flag_ai_posts, true)
        stub_admin_config(:enable_post_flags, false)
        @upload = create(:ai_upload, uploader: @user)
        perform_enqueued_jobs(only: AiCheckJob)
        @post = @upload.post&.reload

        assert_not_nil(@post)
        assert_empty(@post.flags.by_system)
      end

      should("be tagged") do
        stub_admin_config(:ai_confidence_threshold, 50)
        stub_admin_config(:tag_ai_posts, true)
        @upload = create(:ai_upload, uploader: @user)
        perform_enqueued_jobs(only: AiCheckJob)
        @post = @upload.post&.reload

        assert_not_nil(@post)
        assert(@post.has_tag?("ai_generated"))
        assert_match(/ai_generated/, @post.locked_tags)
      end

      should("keep the correct uploader and editor") do
        stub_admin_config(:ai_confidence_threshold, 50)
        stub_admin_config(:flag_ai_posts, true)
        stub_admin_config(:tag_ai_posts, true)
        @upload = create(:ai_upload, uploader: @user)
        perform_enqueued_jobs(only: AiCheckJob)
        @post = @upload.post&.reload

        assert_not_nil(@post)
        assert_equal(@user.id, @post.uploader_id)
        assert_equal(@user.id, @post.versions.first.updater_id)
        assert_equal(User.system.id, @post.versions.second.updater_id)
      end
    end
  end
end
