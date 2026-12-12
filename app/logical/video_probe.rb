# frozen_string_literal: true

# Container and stream metadata for a video, gif or audio file, from one ffprobe run. Replaces streamio-ffmpeg's
# FFMPEG::Movie, which ran ffprobe without any limits, and has the same attributes since they're stored in
# media_metadata
class VideoProbe
  UNSUPPORTED_CODEC_PATTERN = /^Unsupported codec with id (\d+) for input stream (\d+)$/

  attr_reader(:path, :duration, :time, :bitrate, :rotation, :creation_time, :video_stream, :video_codec, :video_bitrate,
              :colorspace, :sar, :dar, :frame_rate, :audio_streams, :audio_stream, :audio_codec, :audio_bitrate,
              :audio_sample_rate, :audio_channels, :audio_tags, :container, :metadata, :format_tags)

  def initialize(path, file_ext = nil)
    raise(Errno::ENOENT, "the file '#{path}' does not exist") unless File.exist?(path)

    @path = path.to_s
    # no -v error, validity depends on ffprobe's default level messages
    stdout, stderr, _status = ExternalCommand.run(Fennec.config.ffprobe_path, *FileMethods.ffmpeg_input(@path, file_ext), "-print_format", "json", "-show_format", "-show_streams", "-show_error", timeout: FileMethods::METADATA_TIMEOUT)
    # container metadata isn't always valid utf-8
    stdout = stdout.scrub
    stderr = stderr.scrub

    begin
      @metadata = JSON.parse(stdout, symbolize_names: true)
    rescue JSON::ParserError
      raise("Could not parse output from ffprobe:\n#{stdout}")
    end

    streams = @metadata[:streams].to_a
    video = streams.find { |stream| stream[:codec_type] == "video" }
    audio = streams.find { |stream| stream[:codec_type] == "audio" }
    @audio_streams = []

    if @metadata.key?(:error)
      @duration = 0
    else
      read_format(@metadata[:format].to_h)
      read_video(video) if video
      @audio_streams = streams.select { |stream| stream[:codec_type] == "audio" }.map { |stream| audio_details(stream) }
      read_audio(@audio_streams.first) if @audio_streams.any?
    end

    unsupported = stderr.each_line.filter_map { |line| line[UNSUPPORTED_CODEC_PATTERN, 2]&.to_i }
    unusable = ->(stream) { stream.nil? || unsupported.include?(stream[:index]) }
    @valid = !(unusable.call(video) && unusable.call(audio)) && !@metadata.key?(:error) && stderr.exclude?("could not find codec parameters")
  end

  def valid?
    @valid
  end

  # swapped when the video is rotated sideways
  def width
    rotation.nil? || rotation == 180 ? @width : @height
  end

  def height
    rotation.nil? || rotation == 180 ? @height : @width
  end

  def resolution
    "#{width}x#{height}" unless width.nil? || height.nil?
  end

  def size
    File.size(path)
  end

  private

  def read_format(format)
    @container = format[:format_name]
    @duration = format[:duration].to_f
    @time = format[:start_time].to_f
    @format_tags = format[:tags]
    @bitrate = format[:bit_rate].to_i
    @creation_time = begin
      Time.parse(@format_tags[:creation_time]) if @format_tags&.key?(:creation_time)
    rescue ArgumentError
      nil
    end
  end

  def read_video(stream)
    @video_codec = stream[:codec_name]
    @colorspace = stream[:pix_fmt]
    @width = stream[:width]
    @height = stream[:height]
    @video_bitrate = stream[:bit_rate].to_i
    @sar = stream[:sample_aspect_ratio]
    @dar = stream[:display_aspect_ratio]
    @frame_rate = Rational(stream[:avg_frame_rate]) if stream[:avg_frame_rate].present? && stream[:avg_frame_rate] != "0/0"
    # before the rotation is read, so the size isn't swapped, the same as streamio-ffmpeg
    @video_stream = "#{stream[:codec_name]} (#{stream[:profile]}) (#{stream[:codec_tag_string]} / #{stream[:codec_tag]}), #{colorspace}, #{resolution} [SAR #{sar} DAR #{dar}]"
    @rotation = stream.dig(:tags, :rotate)&.to_i
  end

  def audio_details(stream)
    {
      index:          stream[:index],
      channels:       stream[:channels].to_i,
      codec_name:     stream[:codec_name],
      sample_rate:    stream[:sample_rate].to_i,
      bitrate:        stream[:bit_rate].to_i,
      channel_layout: stream[:channel_layout],
      # streamio-ffmpeg read this from a key that doesn't exist, so it was always nil
      tags:           nil,
      overview:       "#{stream[:codec_name]} (#{stream[:codec_tag_string]} / #{stream[:codec_tag]}), #{stream[:sample_rate]} Hz, #{stream[:channel_layout]}, #{stream[:sample_fmt]}, #{stream[:bit_rate]} bit/s",
    }
  end

  def read_audio(stream)
    @audio_channels = stream[:channels]
    @audio_codec = stream[:codec_name]
    @audio_sample_rate = stream[:sample_rate]
    @audio_bitrate = stream[:bitrate]
    @audio_tags = nil
    @audio_stream = stream[:overview]
  end
end
