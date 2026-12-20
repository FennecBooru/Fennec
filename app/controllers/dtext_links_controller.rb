# frozen_string_literal: true

class DtextLinksController < ApplicationController
  respond_to(:html, :json)

  openapi("Search DText Links", "Links to wiki pages and other sites.", tag: "DText") do
    search(DtextLink)
    returns([DtextLink])
  end
  def index
    @dtext_links = authorize(DtextLink).html_preload(request, :model)
                                       .search_current(search_params(DtextLink))
                                       .paginate(params[:page], limit: params[:limit])
    respond_with(@dtext_links)
  end
end
