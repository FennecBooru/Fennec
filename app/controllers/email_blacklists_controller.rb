# frozen_string_literal: true

class EmailBlacklistsController < ApplicationController
  respond_to(:html, :json, :js)
  requires_email

  openapi("Search Email Blacklists", "You must be Admin+.", login: true) do
    search(EmailBlacklist)
    returns([EmailBlacklist])
    errors(403)
  end
  def index
    @blacklists = authorize(EmailBlacklist).html_includes(request, :creator)
                                           .search_current(search_params(EmailBlacklist))
                                           .paginate(params[:page], limit: params[:limit])
    respond_with(@blacklists)
  end

  def new
    @blacklist = authorize(EmailBlacklist.new_with_current(:creator))
  end

  openapi("Create Email Blacklist", "You must be Admin+.") do
    body(EmailBlacklist, required: %i[domain reason])
    returns(EmailBlacklist, status: 201)
    errors(403, 422)
  end
  def create
    @blacklist = authorize(EmailBlacklist.new_with_current(:creator, permitted_attributes(EmailBlacklist)))
    @blacklist.save
    respond_with(@blacklist, location: email_blacklists_path)
  end

  openapi("Delete Email Blacklist", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @blacklist = authorize(EmailBlacklist.find(params[:id]))
    @blacklist.destroy_with_current(:destroyer)
    respond_with(@blacklist)
  end
end
