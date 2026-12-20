# frozen_string_literal: true

module StaffWikis
  class VersionsController < ApplicationController
    respond_to(:html, :json)

    openapi("Search Staff Wiki Page Versions", "You must be Janitor+.", login: true) do
      search(StaffWikiVersion)
      returns([StaffWikiVersion])
      errors(403)
    end
    def index
      @staff_wiki_versions = authorize(StaffWikiVersion).html_includes(request, :updater)
                                                        .search_current(search_params(StaffWikiVersion))
                                                        .paginate(params[:page], limit: params[:limit])
      respond_with(@staff_wiki_versions)
    end

    openapi("Get Staff Wiki Page Version", "You must be Janitor+.") do
      returns(StaffWikiVersion)
      errors(403, 404)
    end
    def show
      @staff_wiki_version = authorize(StaffWikiVersion.find(params[:id]))
      respond_with(@staff_wiki_version)
    end

    def diff
      authorize(StaffWikiVersion)
      if params[:thispage].blank? || params[:otherpage].blank?
        redirect_back_or_to(staff_wikis_path, notice: "You must select two versions to diff")
        return
      end

      @thispage = StaffWikiVersion.find(params[:thispage])
      @otherpage = StaffWikiVersion.find(params[:otherpage])
    end
  end
end
