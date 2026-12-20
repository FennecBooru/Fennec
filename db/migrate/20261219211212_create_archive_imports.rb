# frozen_string_literal: true

class CreateArchiveImports < ActiveRecord::Migration[8.1]
  def change
    create_table(:archive_imports) do |t|
      t.references(:creator, null: false, foreign_key: { to_table: :users })
      t.inet(:creator_ip_addr, null: false)
      t.string(:kind, null: false, default: "folder")
      t.string(:path, null: false, default: "")
      t.string(:query, null: false, default: "")
      t.boolean(:move_done, null: false, default: false)
      t.boolean(:import_pools, null: false, default: false)
      t.string(:status, null: false, default: "pending")
      t.text(:status_message)
      t.timestamps
    end

    create_table(:archive_import_items) do |t|
      t.references(:archive_import, null: false, foreign_key: true)
      t.string(:path, null: false)
      t.string(:status, null: false, default: "pending")
      t.text(:status_message)
      t.string(:md5)
      t.references(:post, foreign_key: { on_delete: :nullify })
      t.bigint(:e621_id, index: true)
      t.bigint(:parent_e621_id, index: true)
      t.bigint(:e621_pool_ids, array: true, null: false, default: [])
      t.jsonb(:data)
      t.timestamps
      t.index(%i[archive_import_id path], unique: true)
    end

    # pools are from a plugin, so there's no foreign key
    create_table(:archive_import_pools) do |t|
      t.bigint(:e621_id, null: false, index: { unique: true })
      t.bigint(:pool_id, null: false)
      t.timestamps
    end
  end
end
