# frozen_string_literal: true

module ArchiveImports
  # the posts of an e621 search
  module E621Source
    module_function

    def validate(import)
      import.errors.add(:query, "can't be blank") if import.query.blank?
    end

    def scan(import)
      client = import.e621_client
      client.each_page(import.query) do |posts|
        E621Post.add_tag_categories(posts, client)
        rows = posts.map { |post| { archive_import_id: import.id, path: "posts/#{post['id']}", e621_id: post["id"], data: post } }
        ArchiveImportItem.insert_all(rows, unique_by: %i[archive_import_id path])
      end
    end

    def import(item)
      post = E621Post.new(item.data)
      # what's already here, or can't be downloaded, isn't downloaded
      return item.import_file(nil, post.metadata, md5: post.md5) if item.duplicate_of(post.md5)
      return item.skip!(post.unavailable_reason) if post.file_url.blank?

      file = item.archive_import.e621_client.download(post.file_url)
      begin
        item.import_file(file, post.metadata, md5: post.md5)
      ensure
        file.close!
      end
    end

    # makes the e621 pools of the posts that were imported
    def sync_pools(import)
      return [] unless import.import_pools? && ArchiveImport.pools_available?
      pool_ids = import.items.where.not(post_id: nil).pluck(:e621_pool_ids).flatten.uniq.sort
      pool_ids.filter_map do |pool_id|
        PoolSync.new(pool_id, client: import.e621_client, user: import.creator, ip_addr: import.creator_ip_addr.to_s).sync!
        nil
      rescue StandardError => e
        "e621 pool ##{pool_id}: #{e.message}"
      end
    end
  end
end
