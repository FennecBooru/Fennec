# frozen_string_literal: true

class AddRelatedTagLimitToAdminConfig < ActiveRecord::Migration[8.1]
  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def change
    add_column(:admin_config, :related_tag_limit, :jsonb, default: { User::Levels::ANONYMOUS => 300 }, null: false)
  end
end
