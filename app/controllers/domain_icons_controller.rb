# frozen_string_literal: true

class DomainIconsController < ApplicationController
  respond_to(:html, :json)
  before_action(:load_domain_icon, only: %i[edit update destroy])

  openapi("Search Domain Icons") do
    search(DomainIcon)
    returns([DomainIcon])
  end
  def index
    @domain_icons = authorize(DomainIcon).with_assets
                                         .search_current(search_params(DomainIcon))
                                         .paginate(params[:page], limit: params[:limit])
    respond_with(@domain_icons)
  end

  def new
    @domain_icon = authorize(DomainIcon.new_with_current(:creator, permitted_attributes(DomainIcon)))
  end

  def edit
    authorize(@domain_icon)
  end

  openapi("Create Domain Icon", "You must be Admin+.") do
    body(DomainIcon, required: %i[file domain], multipart: true) do
      field(:file, :file)
      field(:aliases_string, :string, "Other domains with the same icon, separated by spaces.")
    end
    returns(DomainIcon, status: 201)
    errors(403, 422)
  end
  def create
    @domain_icon = authorize(DomainIcon.new_with_current(:creator, permitted_attributes(DomainIcon)))
    @domain_icon.save
    respond_with(@domain_icon, location: domain_icons_path)
  end

  openapi("Edit Domain Icon", "You must be Admin+.") do
    body(DomainIcon, multipart: true) do
      field(:file, :file)
      field(:aliases_string, :string, "Other domains with the same icon, separated by spaces.")
    end
    returns(204)
    errors(403, 404, 422)
  end
  def update
    authorize(@domain_icon)
    @domain_icon.update_with_current(:updater, permitted_attributes(@domain_icon))
    respond_with(@domain_icon, location: domain_icons_path)
  end

  openapi("Delete Domain Icon", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    authorize(@domain_icon)
    @domain_icon.destroy_with_current(:destroyer)
    respond_with(@domain_icon, location: domain_icons_path)
  end

  private

  def load_domain_icon
    @domain_icon = DomainIcon.find(params[:id])
  end
end
