# frozen_string_literal: true

class CreatePostDeletions < ActiveRecord::Migration[8.1]
  def change
    create_table(:post_deletions) do |t|
      t.references(:post, foreign_key: true, null: false)
      t.references(:deleter, foreign_key: { to_table: :users }, null: false)
      t.inet(:deleter_ip_addr, null: false, index: true)
      t.references(:undeleter, foreign_key: { to_table: :users })
      t.inet(:undeleter_ip_addr)
      t.text(:reason, null: false)
      t.boolean(:is_undeleted, null: false, default: false)
      # the flag it was copied from, deletions used to be stored with them
      t.bigint(:source_post_flag_id, index: { unique: true })
      t.timestamps
      t.datetime(:undeleted_at)
      t.index(:post_id, unique: true, where: "is_undeleted = false", name: "index_post_deletions_on_active_post_id")
      t.index(:created_at)
      t.index("to_tsvector('english', reason)", using: :gin, name: "index_post_deletions_on_reason_tsvector")
    end
  end
end
