# frozen_string_literal: true

class MoveUserBitPrefsToPreferences < ActiveRecord::Migration[8.1]
  BITS = {
    description_collapsed_initially: 0,
    hide_comments:                   1,
    show_hidden_comments:            2,
    receive_email_notifications:     3,
    enable_keyboard_navigation:      4,
    enable_privacy_mode:             5,
    style_usernames:                 6,
    enable_autocomplete:             7,
    can_approve_posts:               8,
    unrestricted_uploads:            9,
    disable_cropped_thumbnails:      10,
    enable_safe_mode:                11,
    disable_responsive_mode:         12,
    no_flagging:                     13,
    disable_user_dmails:             14,
    enable_compact_uploader:         15,
    no_replacements:                 16,
    move_related_thumbnails:         17,
    enable_hover_zoom:               18,
    hover_zoom_shift:                19,
    hover_zoom_sticky_shift:         20,
    hover_zoom_play_audio:           21,
    can_manage_aibur:                22,
    force_name_change:               23,
    show_post_uploader:              24,
    go_to_recent_forum_post:         25,
    disable_colors:                  26,
    no_aibur_voting:                 27,
    email_verified:                  28,
    unique_views:                    29,
    forum_unread_bubble:             30,
    forum_unread_italic:             31,
    age_verified:                    32,
    can_upload_in_progress:          33,
    disable_character_tag_grouping:  34,
    allow_dmail_api:                 35,
    can_manage_oauth_applications:   36,
  }.freeze
  OLD_INDEXES = %i[can_approve_posts enable_privacy_mode unrestricted_uploads can_manage_aibur].freeze

  def up
    add_column(:users, :preferences, :jsonb, null: false, default: {})
    execute(<<~SQL.squish)
      UPDATE users SET preferences = (
        SELECT COALESCE(jsonb_object_agg(name, true), '{}'::jsonb) FROM (VALUES #{values}) AS prefs(name, bit)
        WHERE users.bit_prefs & (1::bigint << prefs.bit) <> 0
      ) WHERE bit_prefs <> 0
    SQL
    OLD_INDEXES.each do |name|
      remove_index(:users, name: :"index_users_on_bit_prefs_#{name}_true")
      remove_index(:users, name: :"index_users_on_bit_prefs_#{name}_false")
    end
    remove_column(:users, :bit_prefs)
    add_index(:users, :preferences, using: :gin, opclass: :jsonb_path_ops)
  end

  def down
    add_column(:users, :bit_prefs, :bigint, null: false, default: 0)
    execute(<<~SQL.squish)
      UPDATE users SET bit_prefs = (
        SELECT COALESCE(SUM(1::bigint << prefs.bit), 0) FROM (VALUES #{values}) AS prefs(name, bit)
        WHERE users.preferences ? prefs.name
      ) WHERE preferences <> '{}'::jsonb
    SQL
    remove_index(:users, :preferences)
    remove_column(:users, :preferences)
    OLD_INDEXES.each do |name|
      bit = 1 << BITS[name]
      add_index(:users, :id, name: :"index_users_on_bit_prefs_#{name}_true", where: "(bit_prefs & #{bit}) = #{bit}")
      add_index(:users, :id, name: :"index_users_on_bit_prefs_#{name}_false", where: "(bit_prefs & #{bit}) = 0")
    end
  end

  private

  def values
    BITS.map { |name, bit| "('#{name}', #{bit})" }.join(", ")
  end
end
