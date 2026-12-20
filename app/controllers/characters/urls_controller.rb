# frozen_string_literal: true

module Characters
  class UrlsController < ApplicationController
    requires_feature(:character_pages)
    respond_to(:json, :html)

    openapi("Search Character URLs", tag: "Character URLs") do
      search(CharacterUrl)
      returns([CharacterUrl]) { field(:character, Character) }
    end
    def index
      @character_urls = authorize(CharacterUrl).includes(:character)
                                               .search_current(search_params(CharacterUrl))
                                               .paginate(params[:page], limit: params[:limit])
      respond_with(@character_urls, include: %i[character])
    end
  end
end
