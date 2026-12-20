# frozen_string_literal: true

class CreateArchiveImportSubscriptions < ActiveRecord::Migration[8.1]
  def change
    create_table(:archive_import_subscriptions) do |t|
      t.references(:creator, null: false, foreign_key: { to_table: :users })
      t.inet(:creator_ip_addr, null: false)
      t.string(:query, null: false)
      t.boolean(:import_pools, null: false, default: false)
      t.integer(:interval_hours, null: false, default: 24)
      t.bigint(:last_e621_id)
      t.datetime(:last_checked_at)
      t.timestamps
    end

    add_reference(:archive_imports, :subscription, foreign_key: { to_table: :archive_import_subscriptions, on_delete: :nullify })
  end
end
