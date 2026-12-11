# frozen_string_literal: true

# Deletes OAuth tokens and grants that can't be used anymore. Expired access tokens are kept while their refresh token
# still works, see RefreshTokenIdleExpiry
class OauthTokenPruneJob < ApplicationJob
  queue_as(:low)

  def perform
    cutoff = RefreshTokenIdleExpiry::IDLE_TIMEOUT.ago
    Doorkeeper::AccessToken.where.lt(revoked_at: 1.day.ago).or(Doorkeeper::AccessToken.where.lt(created_at: cutoff)).in_batches(&:delete_all)
    Doorkeeper::AccessGrant.where.lt(revoked_at: 1.day.ago).or(Doorkeeper::AccessGrant.where.lt(created_at: 1.day.ago)).in_batches(&:delete_all)
  end
end
