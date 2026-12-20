# frozen_string_literal: true

class PluginPolicy < ApplicationPolicy
  def index?
    user.is_admin?
  end
end
