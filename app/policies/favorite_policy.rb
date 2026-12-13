# frozen_string_literal: true

class FavoritePolicy < ApplicationPolicy
  def index?
    allowed?
  end

  def clear?
    allowed?
  end

  def create?
    allowed?
  end

  def destroy?
    allowed?
  end

  def api_attributes
    super + %i[post]
  end

  private

  def allowed?
    Feature.enabled?(:favorites) && (unbanned? || user.is_pending?)
  end
end
