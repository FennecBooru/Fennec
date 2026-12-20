# frozen_string_literal: true

class CreateExampleStars < ActiveRecord::Migration[8.1]
  def change
    create_table(:example_stars) do |t|
      t.references(:post, null: false, foreign_key: true)
      t.references(:creator, null: false, foreign_key: { to_table: :users })
      t.inet(:creator_ip_addr, null: false)
      t.string(:note, null: false, default: "")
      t.timestamps
    end
  end
end
