# frozen_string_literal: true

class Autotagger
  TAGS = [
    [%w[superabsurd_res],       ->(post) { post.image_width >= 10_000 && post.image_height >= 10_000 }],
    [%w[absurd_res],            ->(post) { post.image_width >= 3200 || post.image_height >= 2400 }],
    [%w[hi_res],                ->(post) { post.image_width >= 1600 || post.image_height >= 1200 }],
    [%w[low_res],               ->(post) { post.image_width <= 500 && post.image_height <= 2400 }],
    [%w[thumbnail],             ->(post) { post.image_width <= 250 && post.image_height <= 250 }],
    [%w[wide_image long_image], ->(post) { post.image_width >= 1024 && post.image_width.to_f / post.image_height >= 4 }],
    [%w[tall_image long_image], ->(post) { post.image_height >= 1024 && post.image_height.to_f / post.image_width >= 4 }],
    [%w[insane_filesize],       ->(post) { post.file_size >= 175.megabytes }],
    [%w[absurd_filesize],       ->(post) { post.file_size >= 125.megabytes }],
    [%w[huge_filesize],         ->(post) { post.file_size >= 75.megabytes }],
    [%w[large_filesize],        ->(post) { post.file_size >= 25.megabytes }],
    [%w[webm],                  ->(post) { post.is_webm? }],
    [%w[mp4],                   ->(post) { post.is_mp4? }],
    [%w[animated_webp],         ->(post) { post.is_animated_webp? }],
    [%w[animated_gif],          ->(post) { post.is_animated_gif? }],
    [%w[animated_png],          ->(post) { post.is_animated_png? }],
    [%w[long_playtime],         ->(post) { post.is_video? && post.duration >= 30 }],
    [%w[short_playtime],        ->(post) { post.is_video? && post.duration < 30 }],
    [%w[sound],                 ->(post) { post.has_sound? }],
    [%w[loud_sound_warning],    ->(post) { post.has_loud_sound? }],
    [%w[invalid_source],        ->(post) { post.invalid_source? }],
    [%w[bad_source],            ->(post) { post.bad_source? }],
  ].freeze

  TAG_NAMES = TAGS.flat_map(&:first).uniq.freeze

  # Created in the important category instead of meta
  IMPORTANT_TAGS = %w[loud_sound_warning].freeze

  attr_accessor(:post)

  # The category an automatic tag is created in, see Tag#set_automatic_tag_category
  def self.category_for(tag_name)
    (IMPORTANT_TAGS.include?(tag_name) && TagCategory.important) || TagCategory.meta || TagCategory.default_id
  end

  def initialize(post)
    @post = post
  end

  # A nil result means unknown, so that tagset is left as it is
  def apply(tags)
    results = TAGS.filter_map do |tagset, proc|
      result = proc.call(post)
      [tagset, result] unless result.nil?
    end
    tags -= results.flat_map(&:first)

    results.each do |tagset, result|
      tags += tagset if result
    end

    tags
  end
end
