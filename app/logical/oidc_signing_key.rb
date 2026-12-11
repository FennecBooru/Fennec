# frozen_string_literal: true

# The RSA key OpenID Connect id tokens are signed with, from the oidc_signing_key or oidc_signing_key_path config
module OidcSigningKey
  class Error < StandardError; end

  module_function

  def pem
    @pem ||= begin
      key = load_pem
      validate!(key)
      key
    end
  end

  def reset!
    @pem = nil
  end

  def load_pem
    return Fennec.config.oidc.signing_key if Fennec.config.oidc.signing_key.present?

    path = Fennec.config.oidc.signing_key_path
    if path.present?
      stat = File.stat(path)
      raise(Error, "#{path} must not be world readable or writable") if stat.world_readable? || stat.world_writable?
      return File.read(path)
    end

    return OpenSSL::PKey::RSA.new(2048).to_pem if Rails.env.test?
    return development_pem if Rails.env.development?
    raise(Error, "No OIDC signing key is configured")
  rescue Errno::ENOENT
    raise(Error, "OIDC signing key file #{path} doesn't exist")
  end

  # kept between restarts so tokens issued earlier still verify
  def development_pem
    path = Rails.root.join("tmp/oidc_signing_key.pem")
    File.write(path, OpenSSL::PKey::RSA.new(2048).to_pem, perm: 0o600) unless path.exist?
    path.read
  end

  def validate!(pem)
    key = OpenSSL::PKey.read(pem)
    raise(Error, "OIDC signing key must be RSA, not #{key.class}") unless key.is_a?(OpenSSL::PKey::RSA)
    raise(Error, "OIDC signing key must be at least 2048 bits") if key.n.num_bits < 2048
  rescue OpenSSL::PKey::PKeyError => e
    raise(Error, "OIDC signing key isn't a valid PEM encoded key: #{e.message}")
  end
end
