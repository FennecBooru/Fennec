# frozen_string_literal: true

# applications the current user has authorized
class OauthAuthorizedApplicationsController < ApplicationController
  requires_feature(:oauth)
  before_action(:member_only)
  before_action(:block_apikey_authentication)
  respond_to(:html, :json)

  def index
    tokens = Doorkeeper::AccessToken.where(resource_owner_id: CurrentUser.id, revoked_at: nil).order(:created_at).group_by(&:application_id)
    @grants = OauthApplication.where(id: tokens.keys).order(:name).map do |app|
      app_tokens = tokens[app.id]
      {
        application:   app,
        scopes:        app_tokens.flat_map { |token| token.scopes.to_a }.uniq,
        authorized_at: app_tokens.first.created_at,
        last_used_at:  app_tokens.filter_map(&:last_used_at).max,
      }
    end
    respond_with(@grants)
  end

  def destroy
    OauthApplication.revoke_tokens_and_grants_for(params[:id], UserResolvable.recursive_resolve(CurrentUser.user))
    notice("Access revoked")
    respond_with(nil, location: oauth_authorized_applications_path)
  end
end
