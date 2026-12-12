# frozen_string_literal: true

require("test_helper")

class VideoProbeTest < ActiveSupport::TestCase
  should("read a video") do
    probe = VideoProbe.new(file_fixture("test-512x512-with-audio.webm").to_s)

    assert_predicate(probe, :valid?)
    assert_equal("matroska,webm", probe.container)
    assert_equal("vp8", probe.video_codec)
    assert_equal("yuv420p", probe.colorspace)
    assert_equal([512, 512], [probe.width, probe.height])
    assert_operator(probe.duration, :>, 0)
    assert_kind_of(Rational, probe.frame_rate)
    assert_equal(1, probe.audio_streams.size)
    assert_equal(probe.audio_streams.first[:codec_name], probe.audio_codec)
  end

  should("read a gif and an audio file") do
    gif = VideoProbe.new(file_fixture("test-animated-86x52.gif").to_s)

    assert_predicate(gif, :valid?)
    assert_equal([86, 52], [gif.width, gif.height])

    audio = VideoProbe.new(file_fixture("test-audio.mp3").to_s)

    assert_predicate(audio, :valid?)
    assert_nil(audio.video_codec)
    assert_equal("mp3", audio.audio_codec)
  end

  should("not read a file as a different type than it was given") do
    assert_not_predicate(VideoProbe.new(file_fixture("test-512x512.webm").to_s, "mp4"), :valid?)
  end

  should("refuse files ffprobe shouldn't read") do
    assert_raises(ArgumentError) { VideoProbe.new(file_fixture("test.jpg").to_s) }
  end

  should("run ffprobe with limits") do
    ExternalCommand.expects(:run).with { |*args, **opts| args.first == Fennec.config.ffprobe_path && opts[:timeout] == FileMethods::METADATA_TIMEOUT }.raises(ExternalCommand::TimeoutError)

    assert_raises(ExternalCommand::TimeoutError) { VideoProbe.new(file_fixture("test-512x512.webm").to_s) }
  end
end
