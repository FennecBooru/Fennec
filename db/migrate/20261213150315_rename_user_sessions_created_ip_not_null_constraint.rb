# frozen_string_literal: true

# The names were still from when the columns were ip_addr and db_exports_enabled
class RenameUserSessionsCreatedIpNotNullConstraint < ActiveRecord::Migration[8.1]
  def change
    rename_constraint_if_exists(:user_sessions, "user_sessions_ip_addr_not_null", "user_sessions_created_ip_not_null")
    rename_constraint_if_exists(:admin_config, "admin_config_db_exports_enabled_not_null", "admin_config_enable_db_exports_not_null")
  end
end
