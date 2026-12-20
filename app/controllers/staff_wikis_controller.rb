# frozen_string_literal: true

class StaffWikisController < ApplicationController
  respond_to(:html, :json)

  openapi("Search Staff Wiki Pages", "You must be Janitor+.", login: true) do
    search(StaffWiki)
    returns([StaffWiki])
    errors(403)
  end
  def index
    @staff_wikis = authorize(StaffWiki).html_includes(request, :updater, :claimant)
                                       .search_current(search_params(StaffWiki))
                                       .paginate(params[:page], limit: params[:limit])
    respond_with(@staff_wikis)
  end

  openapi("Get Staff Wiki Page", "You must be Janitor+.") do
    returns(StaffWiki)
    errors(403, 404)
  end
  def show
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    respond_with(@staff_wiki)
  end

  def new
    @staff_wiki = authorize(StaffWiki.new_with_current(:creator, permitted_attributes(StaffWiki)))
    respond_with(@staff_wiki)
  end

  def edit
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    respond_with(@staff_wiki)
  end

  openapi("Create Staff Wiki Page", "You must be Janitor+.") do
    body(StaffWiki, required: %i[title]) do
      field(:edit_reason, :string)
      field(:related_type, :string, "A reference to add, see the references endpoint.", enum: StaffWikiRef.types)
      field(:related_id, :integer)
    end
    returns(StaffWiki, status: 201)
    errors(403, 422)
  end
  def create
    @staff_wiki = authorize(StaffWiki.new_with_current(:creator, permitted_attributes(StaffWiki)))
    @staff_wiki.save
    respond_with(@staff_wiki)
  end

  openapi("Edit Staff Wiki Page", "You must be Janitor+.") do
    body(StaffWiki) { field(:edit_reason, :string) }
    returns(204)
    errors(403, 404, 422)
  end
  def update
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.update_with_current(:updater, permitted_attributes(@staff_wiki))
    respond_with(@staff_wiki)
  end

  openapi("Delete Staff Wiki Page", "You must be Admin+. Its history is deleted with it.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.destroy_with_current(:destroyer)
    notice("Page deleted")
    respond_with(@staff_wiki)
  end

  openapi("Revert Staff Wiki Page", "You must be Janitor+.") do
    param(:version_id, :integer, "The version ID to revert to.", required: true)
    returns(204)
    errors(403, 404, 422)
  end
  def revert
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @version = @staff_wiki.versions.find(params[:version_id])
    @staff_wiki.revert_to!(@version, CurrentUser.user)
    notice("Page was reverted")
    respond_with(@staff_wiki)
  end

  openapi("Claim Staff Wiki Page", "You must be Janitor+. Marks you as the one handling it.") do
    returns(204)
    errors(403, 404)
  end
  def claim
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.update_columns(claimant_id: CurrentUser.id)
    respond_with(@staff_wiki)
  end

  openapi("Unclaim Staff Wiki Page", "You must be Janitor+.") do
    returns(204)
    errors(403, 404)
  end
  def unclaim
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.update_columns(claimant_id: nil)
    respond_with(@staff_wiki)
  end
end
