# frozen_string_literal: true

class UsageReportPolicy < ApplicationPolicy
  def show?
    user.is_owner?
  end

  def dismiss?
    show?
  end

  def reset?
    show?
  end

  def send_now?
    show?
  end

  def destroy?
    show?
  end
end
