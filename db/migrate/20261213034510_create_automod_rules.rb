# frozen_string_literal: true

class CreateAutomodRules < ActiveRecord::Migration[8.1]
  def change
    create_table(:automod_rules) do |t|
      t.references(:creator, foreign_key: { to_table: :users }, null: false)
      t.inet(:creator_ip_addr, null: false)
      t.references(:updater, foreign_key: { to_table: :users }, null: false)
      t.inet(:updater_ip_addr, null: false)
      t.string(:name, null: false)
      t.text(:description, null: false, default: "")
      t.text(:regex, null: false)
      t.boolean(:enabled, null: false, default: true)
      t.integer(:apply_to, null: false, default: 0)
      t.timestamps
      t.index("lower(name)", unique: true)
    end
  end
end
