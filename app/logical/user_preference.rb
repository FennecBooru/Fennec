# frozen_string_literal: true

# The keys of users.preferences, each one is a method on users, like user.no_flagging?
# Only the true ones are stored, so removing one leaves nothing to clean up.
module UserPreference
  # settable: users can change it in their settings
  # private: in the api for the user themselves
  # public: in the api for everyone
  # editable_by: the method staff need to pass to change it for someone
  # description: for mod actions, changes aren't logged without one
  # revoke_on_ban: taken away when the user is banned
  # keep_on_deletion: kept when the user deletes their account, everything else is cleared
  Preference = Struct.new(:name, :settable, :private, :public, :editable_by, :description, :revoke_on_ban, :keep_on_deletion)

  mattr_accessor(:all, default: [])

  module_function

  def define(name, settable: false, private: true, public: false, editable_by: nil, description: nil, revoke_on_ban: false, keep_on_deletion: false)
    raise(ArgumentError, "Invalid user preference name: #{name}") unless name.to_s.match?(/\A[a-z][a-z0-9_]*\z/)
    raise(ArgumentError, "User preference already exists: #{name}") if all.any? { |pref| pref.name == name }
    self.all += [Preference.new(name, settable, private, public, editable_by, description, revoke_on_ban, keep_on_deletion)]
  end

  def find(name)
    all.find { |pref| pref.name == name.to_sym } || raise(ArgumentError, "Unknown user preference: #{name}")
  end

  # kind: one of the options above, like :settable
  def names(kind)
    all.select(&kind).map(&:name)
  end

  def editable_by(user)
    all.select { |pref| pref.editable_by && user.send(pref.editable_by) }
  end

  define(:description_collapsed_initially, settable: true)
  define(:hide_comments, settable: true)
  define(:show_hidden_comments, settable: true)
  define(:receive_email_notifications, settable: true)
  define(:enable_keyboard_navigation, settable: true)
  define(:enable_privacy_mode, settable: true, editable_by: :is_admin?)
  define(:style_usernames, settable: true)
  define(:enable_autocomplete, settable: true)
  define(:can_approve_posts, public: true, editable_by: :is_admin?, description: "approve posts", revoke_on_ban: true)
  define(:unrestricted_uploads, public: true, editable_by: :is_admin?, description: "unrestricted uploads", revoke_on_ban: true)
  define(:disable_cropped_thumbnails, settable: true)
  define(:enable_safe_mode, settable: true)
  define(:disable_responsive_mode, settable: true)
  define(:no_flagging, private: false, editable_by: :is_admin?, description: "flagging ban", keep_on_deletion: true)
  define(:disable_private_messages, settable: true, public: true)
  define(:enable_compact_uploader)
  define(:no_replacements, private: false, editable_by: :is_admin?, description: "replacements ban", keep_on_deletion: true)
  define(:move_related_thumbnails, settable: true)
  define(:enable_hover_zoom, settable: true)
  define(:hover_zoom_shift, settable: true)
  define(:hover_zoom_sticky_shift, settable: true)
  define(:hover_zoom_play_audio, settable: true)
  define(:can_manage_aibur, public: true, editable_by: :is_owner?, description: "manage tag change requests", revoke_on_ban: true)
  define(:force_name_change, private: false, editable_by: :is_admin?)
  define(:show_post_uploader, settable: true)
  define(:go_to_recent_forum_post, settable: true)
  define(:disable_colors, settable: true)
  define(:no_aibur_voting, private: false, editable_by: :is_admin?, description: "tag change request voting ban", keep_on_deletion: true)
  define(:email_verified, public: true, editable_by: :is_owner?)
  define(:unique_views, settable: true)
  define(:forum_unread_bubble, settable: true, private: false)
  define(:forum_unread_italic, settable: true, private: false)
  define(:age_verified, private: false, editable_by: :is_owner?)
  define(:can_upload_in_progress, public: true, editable_by: :is_admin?, description: "upload in-progress posts", revoke_on_ban: true)
  define(:disable_character_tag_grouping, settable: true)
  define(:allow_private_message_api, editable_by: :is_admin?, description: "private message creation api access", revoke_on_ban: true)
  define(:can_manage_oauth_applications, editable_by: :is_admin?, description: "oauth application management", revoke_on_ban: true)
end
