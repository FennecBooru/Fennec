# frozen_string_literal: true

class AddPluginSettingsToAdminConfig < ActiveRecord::Migration[8.1]
  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def change
    add_column(:admin_config, :plugin_settings, :jsonb, default: {}, null: false)
  end
end
