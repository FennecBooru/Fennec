# frozen_string_literal: true

class ArchiveImportItem < ApplicationRecord
  belongs_to(:archive_import)
  belongs_to(:post, optional: true)
  enum(:status, %i[pending imported duplicate skipped failed].index_with(&:to_s))

  module SearchMethods
    def query_dsl
      super
        .field(:status)
        .field(:path, like: true)
        .field(:md5)
        .field(:post_id)
        .field(:e621_id)
    end
  end

  extend(SearchMethods)

  def import!
    archive_import.source.import.call(self)
  rescue StandardError => e
    update!(status: "failed", status_message: "#{e.class}: #{e.message}")
  end

  def url
    archive_import.source.item_url&.call(self)
  end

  # For sources. Makes a post from the file, or links to the one that's already here. The file can be nil when there's one
  def import_file(io, metadata, md5:)
    assign_attributes(md5: md5, e621_id: metadata.e621_id, parent_e621_id: metadata.parent_e621_id, e621_pool_ids: metadata.e621_pool_ids)
    existing = duplicate_of(md5)
    return finish("duplicate", existing, metadata) if existing
    raise(ArgumentError, "there's no file to import") if io.nil?

    upload = Upload.new(uploader: archive_import.creator, uploader_ip_addr: archive_import.creator_ip_addr, file: io, rating: "q", tag_string: metadata.tag_string, source: metadata.source, description: metadata.description.to_s, parent_id: parent_post_id)
    upload.save
    return finish("duplicate", Post.find_by(id: upload.duplicate_post_id), metadata) if upload.duplicate?
    return update!(status: "failed", status_message: upload.errors.full_messages.join("; ")) if upload.post.blank?

    finish("imported", upload.post, metadata)
    link_children
  end

  # For sources, for what can't be imported
  def skip!(reason)
    update!(status: "skipped", status_message: reason)
  end

  # For sources, to not download what's already here
  def duplicate_of(md5)
    UploadMediaAsset.duplicates_of(md5).first&.post if md5.present?
  end

  private

  def finish(status, post, metadata)
    merge_into(post, metadata) if status == "duplicate" && post && archive_import.merge_tags?
    update!(status: status, post: post, status_message: nil)
    ArchiveImports.item_hooks.each_value { |hook| hook.call(self, post, metadata) }
  end

  # adds the tags and sources a post here doesn't have yet
  def merge_into(post, metadata)
    tags = metadata.tag_string.split.reject { |tag| tag.start_with?("rating:") || tag == "tagme" }
    sources = metadata.source.to_s.lines.map(&:strip) - post.source.lines.map(&:strip)
    return if tags.empty? && sources.empty?
    post.update!(tag_string: "#{post.tag_string} #{tags.join(' ')}", source: [*post.source.lines.map(&:strip), *sources].compact_blank.join("\n"),
                 updater: archive_import.creator, updater_ip_addr: archive_import.creator_ip_addr)
  end

  def parent_post_id
    return if parent_e621_id.blank?
    ArchiveImportItem.where(e621_id: parent_e621_id).where.not(post_id: nil).pick(:post_id)
  end

  # children imported before their parent
  def link_children
    return if e621_id.blank?
    ArchiveImportItem.where(parent_e621_id: e621_id).where.not(post_id: nil).includes(:post).find_each do |child|
      child.post.update(parent_id: post_id) if child.post.parent_id.nil?
    end
  end
end
