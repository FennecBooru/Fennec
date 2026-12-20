# frozen_string_literal: true

class OauthApplication < ApplicationRecord
  include(::Doorkeeper::Orm::ActiveRecord::Mixins::Application)

  attr_accessor(:authorization_denial_reason)

  validates(:name, length: { maximum: 100 })
  validates(:description, length: { maximum: 500 })
  validates(:homepage_url, length: { maximum: 2048 }, format: { with: %r{\Ahttps?://}, message: "must start with http:// or https://" }, allow_blank: true)
  validates(:scopes, presence: true)
  validates(:minimum_user_level, inclusion: { in: ->(_) { [0] + User::VALID_LEVELS } })
  validate(:validate_scopes, if: :scopes_changed?)
  validate(:validate_owner_limit, on: :create)

  module SearchMethods
    def apply_order(params)
      order_with(%i[name], params[:order])
    end

    def query_dsl
      super
        .field(:name_matches, :name)
        .custom(:owner_name, ->(q, v) { q.where(owner_type: "User", owner_id: User.name_to_id(v)) })
        .custom(:owner_id, ->(q, v) { q.where(owner_type: "User", owner_id: v) }, type: :integer)
    end
  end

  extend(SearchMethods)

  # why resource_owner can't use the application, or nil if they can
  def authorization_denial_reason_for(resource_owner)
    if owner.is_a?(User) && !owner.can_register_oauth_applications?
      "This application is no longer available."
    elsif resource_owner.nil? || resource_owner.is_banned?
      "Your account can't use this application."
    elsif resource_owner.level < minimum_user_level
      "You don't have access to this application."
    end
  end

  def scope_list
    scopes.to_a
  end

  def redirect_uris
    redirect_uri.to_s.split
  end

  def validate_scopes
    invalid = scope_list.reject { |scope| OauthScopes.valid?(scope) }
    errors.add(:scopes, "contains invalid scopes: #{invalid.join(', ')}") if invalid.any?
  end

  def validate_owner_limit
    return unless owner.is_a?(User) && !owner.is_admin?
    limit = AdminConfig.instance.oauth_application_limit
    errors.add(:base, "You can only have #{limit} applications") if OauthApplication.where(owner: owner).count >= limit
  end
end
