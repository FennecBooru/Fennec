# frozen_string_literal: true

class StaffWikiPolicy < ApplicationPolicy
  def index?
    user.is_staff?
  end

  def create?
    index?
  end

  def update?
    index?
  end

  def destroy?
    user.is_admin?
  end

  def revert?
    update?
  end

  def claim?
    update?
  end

  def unclaim?
    update?
  end

  def permitted_attributes
    %i[title body edit_reason]
  end

  def permitted_attributes_for_create
    super + %i[related_type related_id]
  end

  def permitted_search_params
    params = super + %i[title body_matches creator_id creator_name updater_id updater_name claimant_id claimant_name editor_id] + nested_search_params(creator: User, updater: User, claimant: User)
    params += %i[ip_addr updater_ip_addr] if can_search_ip_addr?
    params
  end
end
