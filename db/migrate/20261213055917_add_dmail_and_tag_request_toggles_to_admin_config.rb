# frozen_string_literal: true

class AddDmailAndTagRequestTogglesToAdminConfig < ActiveRecord::Migration[8.1]
  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def change
    add_column(:admin_config, :enable_user_dmails, :boolean, default: true, null: false)
    add_column(:admin_config, :enable_tag_change_requests, :boolean, default: true, null: false)
  end
end
