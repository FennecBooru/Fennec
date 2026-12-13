# frozen_string_literal: true

class AddAutomodAndReplacementTogglesToAdminConfig < ActiveRecord::Migration[8.1]
  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def change
    add_column(:admin_config, :enable_automod, :boolean, default: true, null: false)
    add_column(:admin_config, :enable_post_replacements, :boolean, default: true, null: false)
  end
end
