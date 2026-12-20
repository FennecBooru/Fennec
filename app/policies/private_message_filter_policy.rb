# frozen_string_literal: true

class PrivateMessageFilterPolicy < ApplicationPolicy
  def show?
    logged_in?
  end

  def update?
    logged_in? && (!record.is_a?(PrivateMessageFilter) || record.owner_id == user.id)
  end

  def permitted_attributes
    %i[words]
  end
end
