# frozen_string_literal: true

# fail on boot instead of on the first login if a configured key is broken
Rails.application.config.after_initialize do
  OidcSigningKey.pem if Rails.env.production? && (Fennec.config.oidc.signing_key.present? || Fennec.config.oidc.signing_key_path.present?)
end
