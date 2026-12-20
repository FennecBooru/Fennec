# frozen_string_literal: true

class AddUserBitprefsIndexes < ActiveRecord::Migration[7.1]
  def change
    { can_approve_posts: 1 << 8, enable_privacy_mode: 1 << 5, unrestricted_uploads: 1 << 9, can_manage_aibur: 1 << 22 }.each do |pref, bit|
      add_index(:users, :id, name: :"index_users_on_bit_prefs_#{pref}_true", where: "(bit_prefs & #{bit}) = #{bit}")
      add_index(:users, :id, name: :"index_users_on_bit_prefs_#{pref}_false", where: "(bit_prefs & #{bit}) = 0")
    end
  end
end
