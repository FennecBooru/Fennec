# frozen_string_literal: true

class CreatePostFlagReasons < ActiveRecord::Migration[8.1]
  def change
    create_table(:post_flag_reasons) do |t|
      t.references(:creator, foreign_key: { to_table: :users }, null: false)
      t.inet(:creator_ip_addr, null: false)
      t.references(:updater, foreign_key: { to_table: :users }, null: false)
      t.inet(:updater_ip_addr, null: false)
      t.string(:name, null: false, index: { unique: true })
      t.string(:reason, null: false)
      t.text(:text, null: false, default: "")
      t.boolean(:require_explanation, null: false, default: false)
      t.boolean(:require_parent, null: false, default: false)
      t.integer(:order, null: false, index: { unique: true })
      t.timestamps
      t.index("lower(reason)", unique: true)
    end
  end
end
