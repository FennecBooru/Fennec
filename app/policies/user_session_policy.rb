# frozen_string_literal: true

class UserSessionPolicy < ApplicationPolicy
  def index?
    logged_in?
  end

  def destroy?
    logged_in? && (!record.is_a?(UserSession) || record.user_id == user.id || user.is_admin?)
  end

  def revoke_others?
    logged_in?
  end

  def permitted_search_params
    params = super + %i[is_active]
    params += %i[user_id user_name user_agent ip_addr revoked_reason] if user.is_admin?
    params
  end

  def visible_for_search(relation)
    q = super
    return q if user.is_admin?
    q.where(user_id: user.id)
  end

  def api_attributes
    super - %i[secret_digest]
  end
end
