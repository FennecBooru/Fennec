# frozen_string_literal: true

# Takes text files and archives as well as media, which are never shown on the site and only linked to
class StaffFileMediaAsset < MediaAsset
  # these can't be told apart from other files by their contents, so they use the extension they were uploaded with
  TEXT_EXTENSIONS = %w[txt log csv json].freeze
  ARCHIVE_TYPES = { "application/zip" => "zip", "application/x-7z-compressed" => "7z" }.freeze

  has_one(:staff_file)
  attr_writer(:original_filename)

  def original_filename
    @original_filename || staff_file&.original_filename
  end

  def self.max_file_sizes
    AdminConfig.max_staff_file_sizes.to_h.to_h { |ext, size| [ext.to_s, size.to_i * 1.megabyte] }
  end

  def self.text_file?(file_path)
    File.open(file_path, "rb") do |file|
      while (chunk = file.read(1.megabyte))
        return false if chunk.include?("\0")
      end
    end
    true
  end

  module StorageMethods
    def path_prefix
      Fennec.config.staff_file_path_prefix
    end

    def protected_secret
      Fennec.config.staff_file_secret
    end

    def is_protected?
      true
    end
  end

  module FileMethods
    def detect_file_ext(file_path)
      type = super
      return type if ::FileMethods::EXTENSIONS.include?(type)
      return ARCHIVE_TYPES[type] if ARCHIVE_TYPES.key?(type)
      ext = File.extname(original_filename.to_s).delete_prefix(".").downcase
      return ext if type == "application/octet-stream" && TEXT_EXTENSIONS.include?(ext) && StaffFileMediaAsset.text_file?(file_path)
      type
    end

    def max_upload_size(file_ext)
      sizes = StaffFileMediaAsset.max_file_sizes
      sizes.fetch(file_ext) { sizes.values.max.to_i }
    end

    def requires_dimensions?
      is_image? || is_video?
    end

    def metadata(file = self.file)
      super || {}
    end

    def validate_file
      sizes = StaffFileMediaAsset.max_file_sizes
      if sizes.exclude?(file_ext)
        errors.add(:file_ext, "#{file_ext} is invalid (only #{sizes.keys.to_sentence} files are allowed)")
      elsif is_image? || is_video?
        FileValidator.new(self, file.path).validate(max_file_sizes: sizes, min_width: 1, min_height: 1)
      elsif file_size > sizes[file_ext]
        errors.add(:file_size, "is too large. Maximum allowed for this file type is #{ApplicationController.helpers.number_to_human_size(sizes[file_ext])}")
      end
    end
  end

  include(StorageMethods)
  include(FileMethods)

  def self.available_includes
    %i[creator staff_file]
  end
end
