# frozen_string_literal: true

class UsersController < ApplicationController
  respond_to(:html, :json)
  skip_before_action(:api_check)
  before_action(:logged_in_only, only: %i[edit upload_limit update])
  openapi_skip(:settings)

  openapi("Search Users") do
    search(User)
    returns([User])
  end
  def index
    if params[:name].present?
      @user = User.find_by_current_or_former_name!(User.normalize_name(params[:name]))
      redirect_to(user_path(@user, n: params[:n]))
    else
      @users = User.search_current(search_params(User))
                   .paginate(params[:page], limit: params[:limit])
      respond_with(@users)
    end
  end

  openapi("Get User") do
    path(:id, %i[integer string], "The ID or name of the user.")
    returns(User)
    errors(404)
  end
  def show
    @user = User.find(User.name_or_id_to_id_forced(params[:id]))
    @presenter = UserPresenter.new(@user, view: view_context)
    respond_with(@user)
  end

  def new
    redirect_to(new_session_path(name: params[:name].presence))
  end

  def edit
    @user = User.find(CurrentUser.user.id)
    raise(User::PrivilegeError, "Must verify account email") unless @user.is_verified?
    respond_with(@user)
  end

  # logged out users only get the settings saved in their browser
  def settings
    unless CurrentUser.user.is_anonymous?
      @user = User.find(CurrentUser.user.id)
      raise(User::PrivilegeError, "Must verify account email") unless @user.is_verified?
    end
    render(:edit)
  end

  def home
    @user = CurrentUser.user
  end

  def search
  end

  def upload_limit
    authorize(User)
    @presenter = UserPresenter.new(CurrentUser.user, view: view_context)
    pieces = CurrentUser.upload_limit_pieces
    @approved_count = pieces.approved
    @deleted_count = pieces.deleted
    @pending_count = pieces.pending
  end

  openapi("Get Current User", "Includes the fields that are only for yourself.", login: true) do
    returns(User)
    errors(403)
  end
  def me
    @user = authorize(CurrentUser.user)
    respond_with(@user)
  end

  def create
    raise(User::PrivilegeError, "Already signed in") unless CurrentUser.user.is_anonymous?
    raise(User::PrivilegeError, "Signups are disabled") unless AdminConfig.instance.enable_signups?
    User.transaction do
      @user = User.new(permitted_attributes(User).merge({ last_ip_addr: request.remote_ip }))
      @user.validate_email_format = true
      @user.email_verified = false if Fennec.config.enable_email? && AdminConfig.instance.enable_email_verification?
      if !Turnstile.enabled? || Turnstile.verify(params["cf-turnstile-response"], action: "signup", remote_ip: request.remote_ip)
        @user.save
        if @user.errors.empty?
          SessionCreator.new(session, cookies, nil, nil, request.remote_ip, request).establish(@user)
          PendingAccountLink.finalize!(session, @user, request: request, category: :linked_account_signup)
          if Fennec.config.enable_email? && AdminConfig.instance.enable_email_verification?
            @user.send_email_confirmation
          end
          UserEvent.create_from_request!(@user, :user_creation, request)
        else
          flash[:notice] = "Sign up failed: #{@user.errors.full_messages.join('; ')}"
        end
        set_current_user
      else
        flash[:notice] = "Sign up failed"
      end
      respond_with(@user)
    end
  rescue ::Mailgun::CommunicationError
    SessionCreator.clear_login(session, cookies)
    @user.errors.add(:email, "There was a problem with your email that prevented sign up")
    @user.id = nil
    flash[:notice] = "There was a problem with your email that prevented sign up"
    respond_with(@user)
  end

  openapi("Edit Current User", "You must have verified your email.") do
    body(User) do
      UserPreference.all.select(&:settable).each { |preference| field(preference.name, :boolean, preference.description) }
      field(:enable_hover_zoom_form, :string, "How hover zoom is turned on, from the settings form.")
      field(:forum_unread_form, :string, "How unread forum topics are shown, `bubble`, `italic`, or anything else for neither.")
      field(:password, :string)
      field(:old_password, :string, "Needed to change the password or email.")
      field(:password_confirmation, :string)
      field(:private_message_filter_attributes, :object) { field(:words, :string) }
    end
    returns(User, status: 201)
    errors(403, 422)
  end
  def update
    @user = User.find(CurrentUser.user.id)
    @user.validate_email_format = true
    raise(User::PrivilegeError, "Must verify account email") unless @user.is_verified?
    attributes = permitted_attributes(@user)
    if (error = password_change_error(attributes))
      @user.errors.add(:base, error)
    else
      @user.update(attributes)
    end
    if @user.errors.any?
      flash[:notice] = @user.errors.full_messages.join("; ")
    else
      if @user.saved_change_to_bcrypt_password_hash?
        UserEvent.create_from_request!(@user, :password_change, request)
        session[:ph] = @user.password_token if CurrentUser.session
      end
      flash[:notice] = "Settings updated"
    end
    respond_with(@user) do |format|
      format.html { redirect_back_or_to(settings_users_path) }
    end
  end

  def custom_style
    authorize(User)
    @css = CustomCss.parse(CurrentUser.user.custom_style)
    expires_in(10.years)
  end

  openapi("Unban User", "You must be Moderator+.") do
    returns(204)
    errors(403, 404, 422 => :MessageError)
  end
  def unban
    @user = authorize(User.find(params[:id]))
    return render_expected_error(422, "User is not banned") unless @user.is_banned?
    @user.unban!(CurrentUser.user)
    notice("User unbanned")
    respond_with(@user)
  end

  openapi("Get User Limits", "You must be the user or Moderator+.", login: true) do
    returns(:object) do
      field(:api, :object) do
        field(:limit, :integer)
        field(:remaining, :integer)
      end
      field(:throttles, [:object]) do
        field(:throttle, :object) do
          field(:name, :string)
          field(:newbie_duration, :integer, nullable: true)
          field(:level, :any)
        end
        field(:bypass, :boolean)
        field(:newbie, :boolean)
        field(:level, :boolean)
        field(:limit, :integer, "Not included if any of the others apply.", nullable: true)
      end
    end
    errors(403, 404)
  end
  def info
    @user = authorize(User.find(params[:id]))
    @info = UserInfo.new(@user)
    respond_with(@info)
  end

  private

  def password_change_error(attributes)
    return if attributes[:password].blank?
    return "Old password can't be blank" if attributes[:old_password].blank?
    PasswordCheck.error_for(@user, attributes[:old_password])
  end
end
