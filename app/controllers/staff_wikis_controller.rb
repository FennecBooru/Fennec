# frozen_string_literal: true

class StaffWikisController < ApplicationController
  respond_to(:html, :json)

  def index
    @staff_wikis = authorize(StaffWiki).html_includes(request, :updater, :claimant)
                                       .search_current(search_params(StaffWiki))
                                       .paginate(params[:page], limit: params[:limit])
    respond_with(@staff_wikis)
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

  def create
    @staff_wiki = authorize(StaffWiki.new_with_current(:creator, permitted_attributes(StaffWiki)))
    @staff_wiki.save
    respond_with(@staff_wiki)
  end

  def update
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.update_with_current(:updater, permitted_attributes(@staff_wiki))
    respond_with(@staff_wiki)
  end

  def destroy
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.destroy_with_current(:destroyer)
    notice("Page deleted")
    respond_with(@staff_wiki)
  end

  def revert
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @version = @staff_wiki.versions.find(params[:version_id])
    @staff_wiki.revert_to!(@version, CurrentUser.user)
    notice("Page was reverted")
    respond_with(@staff_wiki)
  end

  def claim
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.update_columns(claimant_id: CurrentUser.id)
    respond_with(@staff_wiki)
  end

  def unclaim
    @staff_wiki = authorize(StaffWiki.find(params[:id]))
    @staff_wiki.update_columns(claimant_id: nil)
    respond_with(@staff_wiki)
  end
end
