# frozen_string_literal: true

# The post format of e621's api, built from our own so the fields plugins add are included.
# https://github.com/e621ng/e621ng/blob/master/app/blueprints/post_blueprint.rb
class E621PostFormat
  attr_reader(:post, :hash, :user)

  def initialize(post, hash, user)
    @post = post
    @hash = hash
    @user = user
  end

  def as_json(extended:)
    flags = hash[:flags] || {}
    relationships = hash[:relationships] || {}

    {
      id:            post.id,
      created_at:    post.created_at,
      updated_at:    post.updated_at,
      change_seq:    post.change_seq,
      files:         files,
      uploader_id:   post.uploader_id,
      uploader_name: post.uploader_name,
      approver_id:   hash[:approver_id],
      stats:         {
        score:         { up: post.up_score, down: post.down_score, total: post.score },
        fav_count:     post.fav_count,
        is_favorited:  post.is_favorited?(user),
        vote:          post.own_vote(user) || 0,
        comment_count: hash[:comment_count] || 0,
        hotness:       nil,
      },
      flags:         {
        pending:       post.is_pending?,
        flagged:       post.is_flagged?,
        note_locked:   flags[:note_locked] || false,
        status_locked: post.is_status_locked?,
        rating_locked: flags[:rating_locked] || false,
        deleted:       post.is_deleted?,
      },
      has:           {
        parent:          post.parent_id.present?,
        children:        relationships[:has_children] || false,
        active_children: relationships[:has_active_children] || false,
        notes:           hash[:has_notes] || false,
        sample:          sample.present?,
      },
      relationships: {
        parent_id: post.parent_id,
        children:  relationships[:children] || [],
      },
      pools:         hash[:pools] || [],
      rating:        hash[:rating],
      locked_tags:   hash[:locked_tags] || [],
      sources:       hash[:sources] || [],
      description:   hash[:description],
      tags:          extended ? hash[:tags] : post.tag_string.split,
    }
  end

  private

  def visible?
    return @visible if instance_variable_defined?(:@visible)
    @visible = post.visible?(user)
  end

  def url(variant)
    post.variant_file_url(variant, user) if visible?
  end

  def preview
    @preview ||= post.find_variant(:preview) if post.has_preview?
  end

  def sample
    @sample ||= post.find_variant(:large) if post.has_large?
  end

  # we only make webp previews and samples, so jpg gets the same url
  def files
    original_url = visible? ? post.file_url(user) : nil
    preview_url = url(preview) if preview
    sample_url = sample ? url(sample) : original_url

    files = {
      meta:     {
        md5:        post.md5,
        ext:        post.file_ext,
        size:       post.file_size,
        duration:   post.duration&.to_f,
        has_sample: sample.present?,
      },
      original: { width: post.image_width, height: post.image_height, url: original_url },
      preview:  { width: preview&.width, height: preview&.height, jpg: preview_url, webp: preview_url },
      sample:   { width: sample&.width || post.image_width, height: sample&.height || post.image_height, jpg: sample_url, webp: sample_url },
    }
    files[:video] = video if post.is_video?
    files
  end

  def video
    asset = post.media_asset
    alt = generated_variant(:original, asset.alt_file_ext)
    variants = alt ? { alt.ext.to_sym => video_entry(alt) } : {}
    samples = Fennec.config.video.variants.keys.filter_map do |name|
      variant = generated_variant(name, "mp4") || generated_variant(name, asset.file_ext)
      [name.to_sym, video_entry(variant)] if variant
    end.to_h

    {
      has:      variants.any? || samples.any?,
      original: { codec: nil, fps: fps, size: post.file_size, width: post.image_width, height: post.image_height, url: visible? ? post.file_url(user) : nil },
      variants: variants,
      samples:  samples,
    }
  end

  def generated_variant(type, ext)
    return if post.media_asset.variants_data.none? { |v| v["type"] == type.to_s && v["ext"] == ext }
    post.find_variant(type, ext)
  end

  def video_entry(variant)
    data = variant.cached_hash
    {
      width:  data["width"] || variant.width,
      height: data["height"] || variant.height,
      codec:  variant.ext == "mp4" ? "avc1.4D401E" : "vp9",
      fps:    fps,
      size:   data["size"],
      url:    url(variant),
    }
  end

  def fps
    return 0.0 if post.framecount.blank? || post.duration.blank? || post.duration == 0
    (post.framecount / post.duration.to_f).round(2)
  end
end
