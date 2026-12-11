# frozen_string_literal: true

class OauthAuthorizationsController < Doorkeeper::AuthorizationsController
  requires_feature(:oauth)
  before_action(:block_apikey_authentication)

  # submitting the consent form redirects to the application, which form-action has to allow
  content_security_policy do |policy|
    origin = redirect_origin if pre_auth.authorizable?
    policy.form_action(:self, origin) if origin
  end

  private

  def redirect_origin
    uri = URI.parse(pre_auth.redirect_uri.to_s)
    return unless uri.scheme && uri.host
    port = ":#{uri.port}" unless uri.port == uri.default_port
    "#{uri.scheme}://#{uri.host}#{port}"
  rescue URI::InvalidURIError
    nil
  end

  # show why authorize_resource_owner_for_client refused, instead of Doorkeeper's generic error
  def render_error
    reason = pre_auth.client&.application&.authorization_denial_reason
    return super if reason.blank?
    render(:error, locals: { error_response: Struct.new(:body).new({ error_description: reason }) }, status: :forbidden)
  end
end
