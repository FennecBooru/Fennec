# frozen_string_literal: true

class StaffWikiRefPolicy < ApplicationPolicy
  def index?
    user.is_staff?
  end

  def create?
    index?
  end

  def bulk_create?
    create?
  end

  def destroy?
    index?
  end

  def permitted_attributes
    %i[related_type related_id]
  end
end
