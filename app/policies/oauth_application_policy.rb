# frozen_string_literal: true

class OauthApplicationPolicy < ApplicationPolicy
  def index?
    logged_in?
  end

  def show?
    owner? || user.is_admin?
  end

  def create?
    user.can_register_oauth_applications?
  end

  def update?
    (owner? && user.can_register_oauth_applications?) || user.is_admin?
  end

  def destroy?
    owner? || user.is_admin?
  end

  def regenerate_secret?
    update?
  end

  def permitted_attributes
    attr = [:name, :description, :homepage_url, :confidential, :redirect_uri, { scopes: [] }]
    attr << :minimum_user_level if user.is_admin?
    attr
  end

  def permitted_search_params
    super + %i[name_matches owner_name owner_id]
  end

  def api_attributes
    super - %i[secret]
  end

  def visible_for_search(relation)
    return relation if user.is_admin?
    relation.where(owner_type: "User", owner_id: user.id)
  end

  private

  def owner?
    !record.is_a?(Class) && record.owner_type == "User" && record.owner_id == user.id
  end
end
