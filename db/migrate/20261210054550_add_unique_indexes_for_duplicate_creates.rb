# frozen_string_literal: true

class AddUniqueIndexesForDuplicateCreates < ActiveRecord::Migration[8.1]
  def change
    remove_index(:pools, "lower((name)::text)", name: "index_pools_on_lower_name")
    add_index(:pools, "lower((name)::text)", name: "index_pools_on_lower_name", unique: true)
    add_index(:post_sets, "lower((name)::text)", name: "index_post_sets_on_lower_name", unique: true)
    add_index(:post_sets, "lower((shortname)::text)", name: "index_post_sets_on_lower_shortname", unique: true)
    add_index(:post_appeals, %i[creator_id post_id], unique: true)
    add_index(:help_pages, :name, unique: true)
  end
end
