# frozen_string_literal: true

# Doorkeeper refresh tokens never expire. They're rotated on each use, so a token's created_at is when it was last used,
# and rejecting old ones gives a 30 day idle timeout. Refreshing also skips authorize_resource_owner_for_client, so
# that's checked again here
module RefreshTokenIdleExpiry
  IDLE_TIMEOUT = 30.days

  private

  def validate_token
    return false unless super && refresh_token.created_at > IDLE_TIMEOUT.ago
    app = refresh_token.application
    app.nil? || app.authorization_denial_reason_for(User.find_by(id: refresh_token.resource_owner_id)).nil?
  end
end

Doorkeeper::OAuth::RefreshTokenRequest.prepend(RefreshTokenIdleExpiry)
