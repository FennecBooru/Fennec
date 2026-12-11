# frozen_string_literal: true

Doorkeeper.configure do
  orm(:active_record)
  base_controller("ApplicationController")
  application_class("OauthApplication")

  # SessionLoader has already run, OauthAuthorizationsController rejects api key and bearer logins
  resource_owner_authenticator do
    if CurrentUser.user.is_anonymous? # rubocop:disable YiffSpace/CurrentOutsideOfRequests
      redirect_to(new_session_path(url: request.fullpath))
      nil
    else
      UserResolvable.recursive_resolve(CurrentUser.user) # rubocop:disable YiffSpace/CurrentOutsideOfRequests
    end
  end

  grant_flows(%w[authorization_code])
  pkce_code_challenge_methods(%w[S256])
  force_pkce

  # applications also list the api permissions they can request, see OauthScopes
  default_scopes(:openid)
  optional_scopes(:profile, :email, :full)

  access_token_expires_in(15.minutes)
  authorization_code_expires_in(5.minutes)
  # rotated on each use, see RefreshTokenIdleExpiry
  use_refresh_token

  hash_token_secrets
  hash_application_secrets

  enable_application_owner(confirmation: true)

  authorize_resource_owner_for_client do |app, resource_owner|
    reason = app.authorization_denial_reason_for(resource_owner)
    app.authorization_denial_reason = reason if reason
    reason.nil?
  end

  # https only, except loopback addresses for native apps (RFC 8252)
  force_ssl_in_redirect_uri do |uri|
    Rails.env.production? && %w[127.0.0.1 [::1]].exclude?(uri.host)
  end

  # skip the consent screen if the user already granted these scopes and hasn't revoked them. Runs in the
  # controller, so @pre_auth has the requested scopes
  skip_authorization do |resource_owner, client|
    requested = @pre_auth.scopes.to_a
    Doorkeeper::AccessToken
      .where(application_id: client.application.id, resource_owner_id: resource_owner.id, revoked_at: nil)
      .any? { |token| (requested - token.scopes.to_a).empty? }
  end
end
