# frozen_string_literal: true

class ArchiveImportSubscriptionPolicy < ApplicationPolicy
  def index?
    user.is_owner?
  end

  def create?
    user.is_owner?
  end

  def update?
    user.is_owner?
  end

  def destroy?
    user.is_owner?
  end

  def check?
    user.is_owner?
  end

  def permitted_attributes
    %i[query import_pools interval_hours]
  end

  def permitted_search_params
    super + %i[query creator_id creator_name] + nested_search_params(creator: User)
  end
end
