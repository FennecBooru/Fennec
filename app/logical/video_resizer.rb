# frozen_string_literal: true

module VideoResizer
  module_function

  def crop(file_path, width, height, frame: nil)
    vp = frame.present? && frame != 0 ? extract_frame(file_path, frame) : first_frame(file_path)
    crop = ImageResizer.crop(vp, width, height, 87)
    vp.close(unlink: true)
    crop
  end

  def first_frame(file_path)
    output_file = Tempfile.new(%w[video-preview .webp], binmode: true)
    stdout, stderr, status = ExternalCommand.run(Fennec.config.ffmpeg_path, "-y", *input_args(file_path), "-frames:v", "1", output_file.path, timeout: FileMethods::SNAPSHOT_TIMEOUT)

    unless status == 0
      Rails.logger.warn("[FFMPEG FRAME STDOUT] #{stdout.chomp!}")
      Rails.logger.warn("[FFMPEG FRAME STDERR] #{stderr.chomp!}")
      raise(StandardError, "could not extract frame")
    end
    output_file
  end

  def extract_frame(file_path, frame)
    output_file = Tempfile.new(%w[video-preview .webp], binmode: true)
    stdout, stderr, status = ExternalCommand.run(Fennec.config.ffmpeg_path, "-y", *input_args(file_path), "-vf", "select=eq(n\\,#{frame - 1})", "-frames:v", "1", output_file.path, timeout: FileMethods::SNAPSHOT_TIMEOUT)

    unless status == 0
      Rails.logger.warn("[FFMPEG FRAME STDOUT] #{stdout.chomp!}")
      Rails.logger.warn("[FFMPEG FRAME STDERR] #{stderr.chomp!}")
      raise(StandardError, "could not extract frame")
    end
    output_file
  end

  def sample(file_path, width: nil, height: nil, frame: nil)
    output_file = Tempfile.new(%w[video-preview .webp], binmode: true)
    if frame.blank? || frame == 0
      opt = %w[-vf thumbnail]
    else
      opt = %W[-vf select=eq(n\\,#{frame - 1})]
    end
    if width
      o = opt.pop
      if height
        opt.push("#{o},scale=w=#{width}:h=#{height}")
      else
        opt.push("#{o},scale=#{width}:-1")
      end
    elsif height
      o = opt.pop
      opt.push("#{o},scale=-1:#{height}")
    end
    stdout, stderr, status = ExternalCommand.run(Fennec.config.ffmpeg_path, "-y", *input_args(file_path), *opt, "-frames:v", "1", output_file.path, timeout: FileMethods::SNAPSHOT_TIMEOUT)

    unless status == 0
      Rails.logger.warn("[FFMPEG SAMPLE STDOUT] #{stdout.chomp!}")
      Rails.logger.warn("[FFMPEG SAMPLE STDERR] #{stderr.chomp!}")
      raise(StandardError, "could not generate sample")
    end
    output_file
  end

  def input_args(file_path)
    ["-threads", FileMethods::DECODE_THREADS.to_s, "-filter_threads", "1", *FileMethods.ffmpeg_input(file_path)]
  end
end
