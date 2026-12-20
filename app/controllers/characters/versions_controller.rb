# frozen_string_literal: true

module Characters
  class VersionsController < ApplicationController
    requires_feature(:character_pages)
    respond_to(:html, :json)

    openapi("Search Character Versions") do
      search(CharacterVersion)
      returns([CharacterVersion])
    end
    def index
      @character_versions = authorize(CharacterVersion).html_includes(request, :updater, character: :wiki_page).search_current(search_params(CharacterVersion)).paginate(params[:page], limit: params[:limit])
      respond_with(@character_versions)
    end
  end
end
