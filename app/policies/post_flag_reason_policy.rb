# frozen_string_literal: true

class PostFlagReasonPolicy < ApplicationPolicy
  def create?
    user.is_admin?
  end

  def update?
    user.is_admin?
  end

  def destroy?
    user.is_admin?
  end

  def reorder?
    user.is_admin?
  end

  def permitted_attributes_for_create
    super + %i[name]
  end

  def permitted_attributes
    %i[reason text require_explanation require_parent order]
  end
end
