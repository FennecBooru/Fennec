# frozen_string_literal: true

class UserSessionPruneJob < ApplicationJob
  queue_as(:low)

  def perform
    UserSession.prune!
  end
end
