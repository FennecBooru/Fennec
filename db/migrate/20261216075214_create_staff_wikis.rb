# frozen_string_literal: true

class CreateStaffWikis < ActiveRecord::Migration[8.1]
  after { AdminConfig.delete_cache }

  def change
    create_table(:staff_wikis) do |t|
      t.references(:creator, foreign_key: { to_table: :users }, null: false)
      t.inet(:creator_ip_addr, null: false)
      t.references(:updater, foreign_key: { to_table: :users }, null: false)
      t.inet(:updater_ip_addr, null: false)
      t.references(:claimant, foreign_key: { to_table: :users })
      t.string(:title, null: false)
      t.text(:body, null: false, default: "")
      t.timestamps
      t.index("lower((title)::text)", name: "index_staff_wikis_on_lower_title", unique: true)
    end

    create_table(:staff_wiki_versions) do |t|
      t.references(:staff_wiki, foreign_key: { on_delete: :cascade }, null: false)
      t.references(:updater, foreign_key: { to_table: :users }, null: false)
      t.inet(:updater_ip_addr, null: false)
      t.string(:title, null: false)
      t.text(:body, null: false, default: "")
      t.string(:reason)
      t.timestamps
    end

    create_table(:staff_wiki_refs) do |t|
      t.references(:staff_wiki, foreign_key: { on_delete: :cascade }, null: false, index: false)
      t.references(:related, polymorphic: true, null: false)
      t.timestamps
      t.index(%i[staff_wiki_id related_type related_id], unique: true)
    end

    create_table(:staff_file_media_assets) do |t|
      t.references(:creator, null: false, foreign_key: { to_table: :users })
      t.references(:media_metadata, null: false, foreign_key: { to_table: :media_metadata })
      t.inet(:creator_ip_addr, null: false)
      t.string(:checksum, limit: 32, index: true)
      t.string(:md5, limit: 32, index: { unique: true, where: "((status)::text = 'active'::text)" })
      t.string(:file_ext)
      t.boolean(:is_animated_png, null: true) # rubocop:disable Rails/ThreeStateBooleanColumn -- only set when completed
      t.boolean(:is_animated_gif, null: true) # rubocop:disable Rails/ThreeStateBooleanColumn -- only set when completed
      t.boolean(:is_animated_webp, null: true) # rubocop:disable Rails/ThreeStateBooleanColumn -- only set when completed
      t.integer(:file_size)
      t.integer(:image_width)
      t.integer(:image_height)
      t.decimal(:duration)
      t.integer(:framecount)
      t.string(:pixel_hash, limit: 32, index: true)
      t.string(:status, null: false, default: "pending")
      t.string(:status_message)
      t.integer(:last_chunk_id, null: false, default: 0)
      t.timestamps
    end

    create_table(:staff_files) do |t|
      t.references(:creator, foreign_key: { to_table: :users }, null: false)
      t.inet(:creator_ip_addr, null: false)
      t.references(:updater, foreign_key: { to_table: :users }, null: false)
      t.inet(:updater_ip_addr, null: false)
      t.references(:staff_file_media_asset, foreign_key: true, null: false)
      t.string(:original_filename, null: false)
      t.string(:title, null: false)
      t.text(:description, null: false, default: "")
      t.timestamps
    end

    add_column(:admin_config, :max_staff_file_sizes, :jsonb, null: false, default: %w[jpg png gif webp mp4 webm txt log csv json zip 7z].index_with(100))
  end
end
