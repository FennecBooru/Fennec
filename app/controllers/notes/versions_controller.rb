# frozen_string_literal: true

module Notes
  class VersionsController < ApplicationController
    requires_feature(:notes)
    respond_to(:html, :json)

    openapi("Search Note Versions") do
      search(NoteVersion)
      returns([NoteVersion])
    end
    def index
      @note_versions = authorize(NoteVersion).html_includes(request, :updater)
                                             .search_current(search_params(NoteVersion))
                                             .paginate(params[:page], limit: params[:limit])
      respond_with(@note_versions)
    end
  end
end
