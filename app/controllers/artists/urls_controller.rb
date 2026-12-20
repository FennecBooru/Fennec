# frozen_string_literal: true

module Artists
  class UrlsController < ApplicationController
    requires_feature(:artist_pages)
    respond_to(:json, :html)

    openapi("Search Artist URLs", tag: "Artist URLs") do
      search(ArtistUrl)
      returns([ArtistUrl]) { field(:artist, Artist) }
    end
    def index
      @artist_urls = authorize(ArtistUrl).includes(:artist)
                                         .search_current(search_params(ArtistUrl))
                                         .paginate(params[:page], limit: params[:limit])
      respond_with(@artist_urls, include: %i[artist])
    end
  end
end
