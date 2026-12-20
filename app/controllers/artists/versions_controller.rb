# frozen_string_literal: true

module Artists
  class VersionsController < ApplicationController
    requires_feature(:artist_pages)
    respond_to(:html, :json)

    openapi("Search Artist Versions") do
      search(ArtistVersion)
      returns([ArtistVersion])
    end
    def index
      @artist_versions = authorize(ArtistVersion).html_includes(request, :updater, artist: :wiki_page).search_current(search_params(ArtistVersion)).paginate(params[:page], limit: params[:limit])
      respond_with(@artist_versions)
    end
  end
end
