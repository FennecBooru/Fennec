# frozen_string_literal: true

class StaffFilePolicy < ApplicationPolicy
  def index?
    user.is_staff?
  end

  def create?
    index?
  end

  def update?
    index? && (user.is_admin? || !record.is_a?(StaffFile) || record.creator_id == user.id)
  end

  def destroy?
    update?
  end

  def permitted_attributes
    %i[title description]
  end

  def permitted_attributes_for_create
    super + %i[file]
  end

  def permitted_search_params
    super + %i[title original_filename description_matches file_ext creator_id creator_name] + nested_search_params(creator: User)
  end

  def api_attributes
    super + %i[apionly_file_url md5 file_ext file_size] - %i[staff_file_media_asset_id]
  end
end
