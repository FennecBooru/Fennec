# frozen_string_literal: true

class AddAvoidPostingCategoriesToAdminConfig < ActiveRecord::Migration[8.1]
  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def change
    add_column(:admin_config, :avoid_posting_categories, :string, default: "artist character", null: false)
  end
end
