# frozen_string_literal: true

class AddFeaturedPostsToWikiPages < ActiveRecord::Migration[8.1]
  def change
    add_column(:wiki_pages, :featured_posts, :bigint, array: true, default: [], null: false)
    add_column(:wiki_page_versions, :featured_posts, :bigint, array: true, default: [], null: false)
    add_column(:admin_config, :wiki_page_max_featured_posts, :integer, default: 6, null: false)
  end
end
