# frozen_string_literal: true

class PostPolicy < ApplicationPolicy
  def show_seq?
    show?
  end

  def random?
    show?
  end

  def update?
    member? && min_level?
  end

  def update_eris?
    user.is_admin?
  end

  def expunge?
    user.is_approver? && user.is_admin?
  end

  def revert?
    member? && min_level?
  end

  def copy_notes?
    Feature.enabled?(:notes) && member?
  end

  def mark_as_translated?
    Feature.enabled?(:notes) && member? && min_level?
  end

  def regenerate_thumbnails?
    user.is_janitor?
  end

  def regenerate_videos?
    user.is_janitor?
  end

  def regenerate_audio_track?
    Feature.enabled?(:audio_tracks) && user.is_janitor?
  end

  def uploaders?
    user.is_janitor?
  end

  def destroy?
    user.is_approver?
  end

  def undelete?
    user.is_approver? && (!(!record.is_a?(Post) || record.is_taken_down?) || user.can_handle_takedowns?)
  end

  def finish_in_progress?
    !record.is_a?(Post) || record.finishable_in_progress?(user)
  end

  def move_favorites?
    user.is_approver?
  end

  def approve?
    Feature.enabled?(:post_approvals) && user.is_approver? && (!record.is_a?(Post) || record.uploader_id != user.id || user.is_admin?)
  end

  def unapprove?
    Feature.enabled?(:post_approvals) && user.is_approver?
  end

  def add_to_pool?
    Feature.enabled?(:pools) && member? && min_level?
  end

  def remove_from_pool?
    Feature.enabled?(:pools) && member? && min_level?
  end

  def favorites?
    Feature.enabled?(:favorites) && unbanned?
  end

  def deleted?
    true
  end

  def ai_check?
    approver?
  end

  def change_locked_tags?
    user.is_admin?
  end

  def favorite?
    policy(record, policy_class: FavoritePolicy).create?
  end

  def unfavorite?
    policy(record, policy_class: FavoritePolicy).destroy?
  end

  def min_level?
    !record.is_a?(Post) || record.can_edit?(user)
  end

  def permitted_attributes_for_update
    attr = %i[
      tag_string old_tag_string
      tag_string_diff source_diff
      ungrouped_tag_string
      source old_source
      parent_id old_parent_id
      description old_description
      edit_reason
    ]
    attr += %i[rating old_rating] if Feature.enabled?(:ratings)
    attr << { character_groups_attributes: [{ characters: [], tags: [] }] }
    attr += %i[thumbnail_frame] if user.is_trusted?
    attr += %i[is_rating_locked] if user.is_trusted? && Feature.enabled?(:ratings)
    attr += %i[is_note_locked] if user.is_janitor? && Feature.enabled?(:notes)
    attr += %i[bg_color] if user.is_janitor?
    attr += %i[is_unlisted] if user.is_approver?
    attr += %i[is_comment_locked] if user.is_moderator? && Feature.enabled?(:comments)
    attr += %i[is_comment_disabled] if user.is_admin? && Feature.enabled?(:comments)
    attr += %i[is_status_locked locked_tags hide_from_anonymous hide_from_search_engines min_edit_level] if user.is_admin?
    attr
  end

  # due to how internals work (inline editing), this is needed
  def permitted_attributes_for_show
    permitted_attributes_for_update
  end

  def permitted_attributes_for_mark_as_translated
    %i[translation_check partially_translated]
  end

  def permitted_search_params_for_uploaders
    permitted_search_params + %i[user_id user_name]
  end

  def api_attributes
    attr = super + %i[has_large apionly_has_visible_children children_ids apionly_is_favorited? apionly_is_voted_up? apionly_is_voted_down?] - %i[fav_string vote_string private_set_ids]
    if record.visible?(user)
      attr += %i[apionly_file_url]
      attr += %i[apionly_large_file_url] if record.has_large?
      attr += %i[apionly_preview_file_url] if record.has_preview?
    else
      attr -= %i[md5 file_ext]
    end
    attr
  end
end
