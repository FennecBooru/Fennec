# frozen_string_literal: true

class UserDeletion
  class ValidationError < StandardError
  end

  # restrictions stay, everything else in bit_prefs is cleared
  RETAINED_PREFERENCES = User::Preferences::NO_FLAGGING | User::Preferences::NO_REPLACEMENTS | User::Preferences::NO_AIBUR_VOTING
  # hides favorites while UserDeletionJob removes them
  FORCED_PREFERENCES = User::Preferences::ENABLE_PRIVACY_MODE

  attr_reader(:user, :password, :request, :deleter)

  # deleter: someone else deleting the account, like from the command line, which skips the checks for deleting your
  # own and doesn't need a password or request
  def initialize(user, password, request, deleter: nil)
    @user = user
    @password = password
    @request = request
    @deleter = deleter
  end

  def delete!
    deleter ? validate_deleter : validate
    create_name_history
    rename_user
    clear_user_settings
    reset_password
    create_mod_action
    create_user_event
    UserDeletionJob.perform_later(user.id)
  end

  private

  def create_name_history
    UserNameChangeRequest.create(desired_name: "user_#{user.id}", change_reason: "user deletion", status: "approved", approver: User.system, skip_limited_validation: true)
  end

  def create_mod_action
    ModAction.log!(deleter || user, :user_delete, user, user_id: user.id)
  end

  def create_user_event
    return if request.nil?
    UserEvent.create_from_request!(user, :user_deletion, request)
  end

  def clear_user_settings
    user.passkeys.destroy_all
    user.api_keys.destroy_all
    user.revoke_oauth_credentials!
    user.update_columns(
      recent_tags:            "",
      favorite_tags:          "",
      blacklisted_tags:       "",
      time_zone:              AdminConfig.instance.default_user_timezone,
      email:                  "",
      email_verification_key: nil,
      avatar_id:              nil,
      profile_about:          "",
      profile_artinfo:        "",
      custom_style:           "",
      level:                  User::Levels::MEMBER,
      mfa_secret:             nil,
      backup_codes:           [],
      webauthn_id:            nil,
      bit_prefs:              (user.bit_prefs & RETAINED_PREFERENCES) | FORCED_PREFERENCES,
    )
  end

  def reset_password
    user.update_columns(password_hash: "", bcrypt_password_hash: "*LK*")
    UserSession.revoke_all!(user, reason: "deletion")
    # update_columns skips the after_update hook, and an old reset link shouldn't bring the account back
    user.invalidate_password_reset_nonces
  end

  def rename_user
    name = "user_#{user.id}"
    n = 0
    name += "~" while User.exists?(name: name) && (n < 10)

    if n == 10
      raise(ValidationError, "New name could not be found")
    end

    user.update_column(:name, name)
    user.update_cache
  end

  def validate_deleter
    raise(ValidationError, "System users can't be deleted") if user.is_system? || user.is_anonymous?
  end

  def validate
    if user.is_banned?
      raise(ValidationError, "Banned users cannot delete their accounts")
    end

    if user.younger_than(1.week)
      raise(ValidationError, "Account must be one week old to be deleted")
    end

    unless User.authenticate(user.name, password)
      raise(ValidationError, "Password is incorrect")
    end

    if user.level >= User::Levels::ADMIN
      raise(ValidationError, "Admins cannot delete their account")
    end
  end
end
