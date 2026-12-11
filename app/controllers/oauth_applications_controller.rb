# frozen_string_literal: true

class OauthApplicationsController < ApplicationController
  requires_feature(:oauth)
  before_action(:block_apikey_authentication)
  before_action(:requires_reauthentication, except: %i[index show])
  before_action(:load_application, except: %i[index new create])
  respond_to(:html, :json)

  def index
    @applications = authorize(OauthApplication).search_current(search_params(OauthApplication)).paginate(params[:page], limit: params[:limit])
    respond_with(@applications)
  end

  def show
    authorize(@application)
    respond_with(@application)
  end

  def new
    @application = authorize(OauthApplication.new(scopes: "openid"))
    respond_with(@application)
  end

  def edit
    authorize(@application)
    respond_with(@application)
  end

  # the secret is hashed, so it can only be shown right after it's created
  def create
    @application = authorize(OauthApplication.new(application_params.merge(owner: UserResolvable.recursive_resolve(CurrentUser.user))))
    if @application.save
      notice("Application created")
      @secret = @application.plaintext_secret
      render(:show)
    else
      render(:new)
    end
  end

  def update
    authorize(@application)
    if @application.update(application_params)
      notice("Application updated")
      redirect_to(oauth_application_path(@application))
    else
      render(:edit)
    end
  end

  def destroy
    authorize(@application)
    @application.destroy
    notice("Application deleted")
    respond_with(@application, location: oauth_applications_path)
  end

  def regenerate_secret
    authorize(@application)
    @application.renew_secret
    @application.save!
    notice("Secret regenerated, the old one no longer works")
    @secret = @application.plaintext_secret
    render(:show)
  end

  private

  def load_application
    @application = OauthApplication.find(params[:id])
  end

  def application_params
    permitted = permitted_attributes(@application || OauthApplication)
    permitted[:scopes] = Array(permitted[:scopes]).compact_blank.join(" ") if permitted.key?(:scopes)
    permitted
  end
end
