# frozen_string_literal: true

class AutomodRulePolicy < ApplicationPolicy
  def index?
    user.is_admin?
  end

  def create?
    user.is_admin?
  end

  def update?
    user.is_admin?
  end

  def destroy?
    user.is_admin?
  end

  def permitted_attributes
    %i[name description regex enabled] + AutomodRule::TARGETS.map(&:to_sym)
  end

  def permitted_search_params
    super + %i[name regex enabled] + nested_search_params(creator: User)
  end
end
