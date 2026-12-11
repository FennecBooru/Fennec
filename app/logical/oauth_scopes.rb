# frozen_string_literal: true

# OAuth scopes: the OpenID Connect ones, full for the whole api, and an api key permission (controller:action) for each route
module OauthScopes
  BASE = %w[openid profile email full].freeze

  module_function

  def list
    BASE + Permissions.list
  end

  def valid?(scope)
    BASE.include?(scope) || Permissions.list.include?(scope)
  end

  def permits?(scopes, controller, action)
    scopes = scopes.to_a
    scopes.include?("full") || scopes.include?("#{controller}:#{action}")
  end

  def description(scope)
    case scope
    when "openid" then "Know who you are"
    when "profile" then "See your username, level and avatar"
    when "email" then "See your email address"
    when "full" then "Do anything you can do through the API"
    else Permissions.route(scope) || scope
    end
  end

  def for_select
    BASE.map { |scope| ["[#{scope}] #{description(scope)}", scope] } + Permissions.for_select
  end
end
