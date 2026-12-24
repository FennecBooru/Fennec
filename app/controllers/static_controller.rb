# frozen_string_literal: true

class StaticController < ApplicationController
  respond_to(:text, only: %i[robots security])
  respond_to(:xml, only: %i[site_map])
  before_action(:ensure_lockdown_disabled, only: %i[discord])
  requires_feature(:discord, hidden: true, only: %i[discord])
  respond_to(:html)

  # see StaticPage
  def page
    @static_page = StaticPage.find(params[:name])
    return render404 if @static_page.nil?
    return feature_unavailable!(hidden: true) unless @static_page.available?(CurrentUser.user)
    @wiki = @static_page.wiki
  end

  def not_found
    render("static/404", formats: %i[html], status: :not_found)
  end

  def error
  end

  def site_map
    if request.format.xml?
      expires_in(1.day, public: true)
      case params[:type]
      when nil, ""
        render(partial: "static/site_maps/index")
      when "main"
        render(partial: "static/site_maps/main")
      when "posts"
        render(partial: "static/site_maps/posts", locals: { from: params[:from].to_i, to: params[:to].to_i })
      end
    end
  end

  def home
  end

  # moved to the settings page
  def theme
    redirect_to(settings_users_path(tab: "appearance"), status: :moved_permanently)
  end

  def toggle_mobile_mode
    if CurrentUser.user.is_member?
      user = CurrentUser.user
      user.disable_responsive_mode = !user.disable_responsive_mode
      user.save
    elsif cookies[:nmm]
      cookies.delete(:nmm)
    else
      cookies.permanent[:nmm] = "1"
    end
    redirect_back_or_to(posts_path)
  end

  def discord
    unless CurrentUser.can_discord?
      raise(User::PrivilegeError, "You must have an account for at least one week in order to join the Discord server.")
    end
    if request.post?
      time = (Time.now + 5.minutes).to_i
      secret = Fennec.config.discord_secret
      hashed_values = Digest::SHA256.hexdigest("#{CurrentUser.user.id};#{CurrentUser.user.name};#{time};#{secret};index")
      query = { user_id: CurrentUser.user.id, user_name: CurrentUser.user.name, time: time, hash: hashed_values }.to_query

      redirect_to("#{Fennec.config.discord_site}?#{query}", allow_other_host: true)
    else
      @page = view_context.safe_wiki(AdminConfig.instance.discord_notice_wiki_page)
    end
  end

  def robots
    expires_in(1.day, public: true)
  end

  def security
    expires_in(1.day, public: true)
  end

  def manifest
    expires_in(1.day, public: true)
    icons = { 36 => "0.75", 48 => "1.0", 72 => "1.5", 96 => "2.0", 144 => "3.0", 192 => "4.0" }.map do |size, density|
      { src: SiteAsset.file_url("android-icon-#{size}x#{size}.png"), sizes: "#{size}x#{size}", type: "image/png", density: density }
    end
    render(json: { name: AdminConfig.instance.app_name, icons: icons })
  end

  def browserconfig
    expires_in(1.day, public: true)
  end

  openapi("Get Route", "Finds the controller and action of a URL.", tag: "Routes") do
    param(:url, :string, required: true)
    param(:method, :string, enum: %w[GET POST PUT PATCH DELETE], default: "GET")
    returns(:object, "Also includes the params in the URL, like the ID") do
      field(:controller, :string)
      field(:action, :string)
      field(:api, :string, "The name of the API key permission.")
    end
    errors(400)
  end
  def recognize_route
    method = params[:method]&.upcase || "GET"
    route = Rails.application.routes.recognize_path(params[:url], method: method)
    route[:api] = "#{route[:controller]}:#{route[:action]}"
    render(json: route)
  rescue ActionController::RoutingError
    render_expected_error(400, "Invalid url: #{method} #{params[:url]}", format: :json)
  end

  private

  def ensure_lockdown_disabled
    access_denied("Discord is disabled") if Security::Lockdown.discord_disabled? && !CurrentUser.user.is_staff?
  end
end
