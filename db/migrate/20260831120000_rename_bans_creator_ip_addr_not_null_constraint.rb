# frozen_string_literal: true

class RenameBansCreatorIpAddrNotNullConstraint < ActiveRecord::Migration[8.1]
  def change
    rename_constraint(:bans, "bans_banner_ip_addr_not_null", "bans_creator_ip_addr_not_null")
  end
end
