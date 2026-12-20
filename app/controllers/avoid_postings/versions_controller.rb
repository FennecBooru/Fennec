# frozen_string_literal: true

module AvoidPostings
  class VersionsController < ApplicationController
    respond_to(:html, :json)
    requires_feature(:avoid_posting)

    openapi("Search Avoid Posting Versions") do
      search(AvoidPostingVersion)
      returns([AvoidPostingVersion])
    end
    def index
      @avoid_posting_versions = authorize(AvoidPostingVersion).html_includes(request, :updater, avoid_posting: :tag)
                                                              .search_current(search_params(AvoidPostingVersion))
                                                              .paginate(params[:page], limit: params[:limit])
      respond_with(@avoid_posting_versions)
    end
  end
end
