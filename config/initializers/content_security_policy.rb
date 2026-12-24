# frozen_string_literal: true

# Be sure to restart your server when you modify this file.

# Define an application-wide content security policy.
# See the Securing Rails Applications Guide for more information:
# https://guides.rubyonrails.org/security.html#content-security-policy-header

Rails.application.configure do
  config.content_security_policy do |policy|
    # the script sends events to the host it's loaded from
    plausible = [Fennec.config.plausible_script_url.presence&.then { |url| URI.join(url, "/").to_s.chomp("/") }].compact
    policy.default_src(:self)
    if Rails.env.development?
      policy.script_src(:self, :unsafe_inline, :unsafe_eval, "https:")
      policy.connect_src(:self, *plausible, "ws://localhost:#{ENV.fetch('EXPOSED_WEBPACKER_PORT', 4003)}")
    else
      policy.script_src(:self, "https://challenges.cloudflare.com", *plausible)
      policy.connect_src(:self, *plausible)
    end
    policy.style_src(:self, :unsafe_inline)
    policy.object_src(:self, Fennec.config.cdn_domain)
    policy.media_src(:self, Fennec.config.cdn_domain)
    policy.frame_ancestors(:self)
    policy.frame_src(:self, "https://challenges.cloudflare.com")
    policy.font_src(:self)
    policy.img_src(:self, :data, :blob, Fennec.config.cdn_domain)
    policy.child_src(:none)
    policy.form_action(:self, *[Fennec.config.discord_site, "discord.com"].compact_blank)
    # Specify URI for violation reports
    # policy.report_uri "/csp-violation-report-endpoint"
  end

  # Generate session nonces for permitted importmap and inline scripts
  unless Rails.env.development?
    config.content_security_policy_nonce_generator = ->(_request) { SecureRandom.base64(16) }
    config.content_security_policy_nonce_directives = %w[script-src]
  end

  # Report violations without enforcing the policy.
  config.content_security_policy_report_only = false
end
