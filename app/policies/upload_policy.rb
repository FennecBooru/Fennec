# frozen_string_literal: true

class UploadPolicy < ApplicationPolicy
  def index?
    user.is_janitor?
  end

  def settings?
    create?
  end

  def permitted_attributes
    attr = %i[file direct_url source tag_string ungrouped_tag_string parent_id description checksum]
    attr += %i[rating] if Feature.enabled?(:ratings)
    attr += %i[as_pending] if user.unrestricted_uploads? && Feature.enabled?(:post_approvals)
    attr += %i[as_in_progress] if user.can_upload_in_progress?
    attr += %i[locked_rating] if user.is_trusted? && Feature.enabled?(:ratings)
    attr += %i[locked_tags] if user.is_admin?
    attr + [{ upload_media_asset_attributes: %i[checksum] }, { character_groups_attributes: [{ characters: [], tags: [] }] }]
  end

  def permitted_search_params
    params = super + %i[uploader_id uploader_name source source_matches parent_id post_id has_post post_tags_match status backtrace tag_string] + nested_search_params(uploader: User)
    params << :rating if Feature.enabled?(:ratings)
    params << :ip_addr if can_search_ip_addr?
    params
  end

  def api_attributes
    super + %i[md5 file_ext file_size image_width image_height status status_message uploader_name media_asset_id] - %i[upload_media_asset_id] - Feature.disabled(:post_attributes)
  end
end
