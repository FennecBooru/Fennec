# frozen_string_literal: true

Doorkeeper::OpenidConnect.configure do
  issuer { |_resource_owner, _application| Fennec.config.hostname }
  protocol { URI.parse(Fennec.config.hostname).scheme.to_sym }

  # loaded on first use, so a missing key only breaks OAuth
  signing_key(-> { OidcSigningKey.pem })

  # id tokens last as long as the access token
  expiration(15.minutes.to_i)

  subject_types_supported([:public])

  resource_owner_from_access_token do |access_token|
    User.find_by(id: access_token.resource_owner_id)
  end

  # these blocks are called with extra arguments, so they can't be symbol procs
  # rubocop:disable Style/SymbolProc
  auth_time_from_resource_owner do |resource_owner|
    resource_owner.last_logged_in_at
  end

  reauthenticate_resource_owner do |_resource_owner, return_to|
    redirect_to(new_session_path(url: return_to))
  end

  subject do |resource_owner, _application|
    resource_owner.id
  end

  claims do
    normal_claim(:preferred_username) { |user| user.name }
    normal_claim(:name) { |user| user.name }
    normal_claim(:updated_at) { |user| user.updated_at.to_i }
    normal_claim(:level, scope: :profile) { |user| user.level }
    normal_claim(:level_string, scope: :profile) { |user| user.level_string }

    normal_claim(:picture) do |user|
      post = user.avatar
      next nil unless post&.visible?(user)
      post.has_crop? ? post.crop_file_url(user) : (post.preview_file_url(user) if post.has_preview?)
    end

    normal_claim(:email) { |user| user.email.presence }
    normal_claim(:email_verified) { |user| user.email.present? && user.email_verified? }
  end
  # rubocop:enable Style/SymbolProc
end
