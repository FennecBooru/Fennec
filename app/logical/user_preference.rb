# frozen_string_literal: true

# The bits of users.bit_prefs, each one is a method on users, like user.no_flagging?
#
# Never change or reuse a bit.
module UserPreference
  BITS = 0..62

  # settable: users can change it in their settings
  # private: in the api for the user themselves
  # public: in the api for everyone
  # editable_by: the method staff need to pass to change it for someone
  # description: for mod actions, changes aren't logged without one
  # revoke_on_ban: taken away when the user is banned
  # keep_on_deletion: kept when the user deletes their account, everything else is cleared
  Preference = Struct.new(:name, :bit, :settable, :private, :public, :editable_by, :description, :revoke_on_ban, :keep_on_deletion) do
    def value
      1 << bit
    end
  end

  mattr_accessor(:all, default: [])

  module_function

  def define(name, bit, settable: false, private: true, public: false, editable_by: nil, description: nil, revoke_on_ban: false, keep_on_deletion: false)
    raise(ArgumentError, "User preference bits have to be in #{BITS}: #{bit}") unless BITS.cover?(bit)
    raise(ArgumentError, "User preference already exists: #{name}") if all.any? { |pref| pref.name == name }
    existing = all.find { |pref| pref.bit == bit }
    raise(ArgumentError, "User preference bit is already used by #{existing.name}: #{bit}") if existing
    self.all += [Preference.new(name, bit, settable, private, public, editable_by, description, revoke_on_ban, keep_on_deletion)]
  end

  def find(name)
    all.find { |pref| pref.name == name.to_sym } || raise(ArgumentError, "Unknown user preference: #{name}")
  end

  def value(name)
    find(name).value
  end

  def map
    all.to_h { |pref| [pref.name.to_s, pref.value] }
  end

  # kind: one of the options above, like :settable
  def names(kind)
    all.select(&kind).map(&:name)
  end

  def editable_by(user)
    all.select { |pref| pref.editable_by && user.send(pref.editable_by) }
  end

  # the bits of every preference with :revoke_on_ban or :keep_on_deletion
  def mask(kind)
    all.select(&kind).sum(&:value)
  end

  define(:description_collapsed_initially, 0, settable: true)
  define(:hide_comments, 1, settable: true)
  define(:show_hidden_comments, 2, settable: true)
  define(:receive_email_notifications, 3, settable: true)
  define(:enable_keyboard_navigation, 4, settable: true)
  define(:enable_privacy_mode, 5, settable: true, editable_by: :is_admin?)
  define(:style_usernames, 6, settable: true)
  define(:enable_autocomplete, 7, settable: true)
  define(:can_approve_posts, 8, public: true, editable_by: :is_admin?, description: "approve posts", revoke_on_ban: true)
  define(:unrestricted_uploads, 9, public: true, editable_by: :is_admin?, description: "unrestricted uploads", revoke_on_ban: true)
  define(:disable_cropped_thumbnails, 10, settable: true)
  define(:enable_safe_mode, 11, settable: true)
  define(:disable_responsive_mode, 12, settable: true)
  define(:no_flagging, 13, private: false, editable_by: :is_admin?, description: "flagging ban", keep_on_deletion: true)
  define(:disable_user_dmails, 14, settable: true, public: true)
  define(:enable_compact_uploader, 15)
  define(:no_replacements, 16, private: false, editable_by: :is_admin?, description: "replacements ban", keep_on_deletion: true)
  define(:move_related_thumbnails, 17, settable: true)
  define(:enable_hover_zoom, 18, settable: true)
  define(:hover_zoom_shift, 19, settable: true)
  define(:hover_zoom_sticky_shift, 20, settable: true)
  define(:hover_zoom_play_audio, 21, settable: true)
  define(:can_manage_aibur, 22, public: true, editable_by: :is_owner?, description: "manage tag change requests", revoke_on_ban: true)
  define(:force_name_change, 23, private: false, editable_by: :is_admin?)
  define(:show_post_uploader, 24, settable: true)
  define(:go_to_recent_forum_post, 25, settable: true)
  define(:disable_colors, 26, settable: true)
  define(:no_aibur_voting, 27, private: false, editable_by: :is_admin?, description: "tag change request voting ban", keep_on_deletion: true)
  define(:email_verified, 28, public: true, editable_by: :is_owner?)
  define(:unique_views, 29, settable: true)
  define(:forum_unread_bubble, 30, settable: true, private: false)
  define(:forum_unread_italic, 31, settable: true, private: false)
  define(:age_verified, 32, private: false, editable_by: :is_owner?)
  define(:can_upload_in_progress, 33, public: true, editable_by: :is_admin?, description: "upload in-progress posts", revoke_on_ban: true)
  define(:disable_character_tag_grouping, 34, settable: true)
  define(:allow_dmail_api, 35, editable_by: :is_admin?, description: "dmail creation api access", revoke_on_ban: true)
  define(:can_manage_oauth_applications, 36, editable_by: :is_admin?, description: "oauth application management", revoke_on_ban: true)
end
