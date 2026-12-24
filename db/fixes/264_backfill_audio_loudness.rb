#!/usr/bin/env ruby
# frozen_string_literal: true

# Measures the audio of every video post and audio track, then updates the sound and loud_sound_warning
# tags to match. Until all of a post's audio has been measured, the autotagger leaves those tags as they are.
# Safe to re-run.

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))

# the models need the newest columns
requires_migration!("20261224120702")

measured = failed = 0
post_ids = Set.new
[[UploadMediaAsset, :post], [AudioTrackMediaAsset, :audio_track]].each do |klass, owner|
  klass.without_timeout do
    klass.where(status: %w[active deleted]).joins(:media_metadata)
         .where("jsonb_array_length(media_metadata.metadata->'audio_streams') > 0")
         .where("NOT media_metadata.metadata ? 'max_loudness'")
         .includes(:media_metadata, owner).find_each do |asset|
           levels = asset.open_file { |file| klass.audio_levels(file.path) }
           if levels.empty?
             failed += 1
             next
           end
           asset.media_metadata.update!(metadata: asset.media_metadata.metadata.merge(levels.stringify_keys))
           measured += 1
           post_id = owner == :post ? asset.post&.id : asset.audio_track&.post_id
           post_ids << post_id if post_id
         end
  end
end
puts("Measured #{measured} files, #{failed} failed")

retagged = 0
Post.where(id: post_ids.to_a).find_each do |post|
  retagged += 1 if post.update_automatic_tags(User.system)
  puts("post ##{post.id}: #{post.errors.full_messages.join('; ')}") if post.errors.any?
end
puts("Updated tags on #{retagged} posts")
