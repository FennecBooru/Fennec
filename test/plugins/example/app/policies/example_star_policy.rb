# frozen_string_literal: true

class ExampleStarPolicy < ApplicationPolicy
  def destroy?
    user.is_moderator?
  end

  def permitted_attributes
    %i[post_id note]
  end
end
