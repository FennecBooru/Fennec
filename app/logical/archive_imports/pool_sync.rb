# frozen_string_literal: true

module ArchiveImports
  # makes an e621 pool here with the posts of it that were imported, in its order
  class PoolSync
    def initialize(e621_id, client:, user:, ip_addr:)
      @e621_id = e621_id
      @client = client
      @user = user
      @ip_addr = ip_addr
    end

    def sync!
      data = @client.pool(@e621_id)
      imported = ArchiveImportItem.where(e621_id: data["post_ids"]).where.not(post_id: nil).pluck(:e621_id, :post_id).to_h
      post_ids = data["post_ids"].filter_map { |id| imported[id] }
      return if post_ids.empty?

      pool = Pool.find_by(id: ArchiveImportPool.where(e621_id: @e621_id).pick(:pool_id))
      if pool
        # posts added here are kept after the ones from e621
        pool.update!(post_ids: post_ids + (pool.post_ids - post_ids), updater: @user.resolvable(@ip_addr))
      else
        pool = Pool.create!(name: name(data["name"]), description: data["description"].to_s.first(AdminConfig.instance.pool_description_max_size), category: data["category"] == "collection" ? "collection" : "series",
                            is_ongoing: data["is_active"] != false, post_ids: post_ids, creator: @user, creator_ip_addr: @ip_addr)
        ArchiveImportPool.upsert({ e621_id: @e621_id, pool_id: pool.id }, unique_by: :e621_id)
      end
      pool
    end

    private

    def name(name)
      name = Pool.normalize_name(name.to_s)
      Pool.find_by_name(name) ? "#{name}_(e621_#{@e621_id})" : name
    end
  end
end
