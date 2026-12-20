# frozen_string_literal: true

class MascotsController < ApplicationController
  requires_feature(:mascots)
  respond_to(:html, :json)

  openapi("Search Mascots") do
    search(Mascot)
    returns([Mascot])
  end
  def index
    @mascots = authorize(Mascot).with_assets
                                .search_current(search_params(Mascot))
                                .paginate(params[:page], limit: params[:limit])
    respond_with(@mascots)
  end

  def new
    @mascot = authorize(Mascot.new_with_current(:creator, permitted_attributes(Mascot)))
  end

  def edit
    @mascot = authorize(Mascot.find(params[:id]))
  end

  openapi("Create Mascot", "You must be Admin+.") do
    body(Mascot, required: %i[file display_name background_color artist_url artist_name], multipart: true) do
      field(:file, :file)
      field(:available_on_string, :string, "Comma separated site names.")
    end
    returns(Mascot, status: 201)
    errors(403, 422)
  end
  def create
    @mascot = authorize(Mascot.new_with_current(:creator, permitted_attributes(Mascot)))
    @mascot.save
    respond_with(@mascot, location: mascots_path)
  end

  openapi("Edit Mascot", "You must be Admin+.") do
    body(Mascot, multipart: true) do
      field(:file, :file)
      field(:available_on_string, :string, "Comma separated site names.")
    end
    returns(204)
    errors(403, 404, 422)
  end
  def update
    @mascot = authorize(Mascot.find(params[:id]))
    @mascot.update_with_current(:updater, permitted_attributes(@mascot))
    respond_with(@mascot, location: mascots_path)
  end

  openapi("Delete Mascot", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @mascot = authorize(Mascot.find(params[:id]))
    @mascot.destroy_with_current(:destroyer)
    respond_with(@mascot)
  end
end
