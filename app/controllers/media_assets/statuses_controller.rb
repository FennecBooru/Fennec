# frozen_string_literal: true

module MediaAssets
  class StatusesController < ApplicationController
    respond_to(:html, :json)

    openapi("Get Post File Status", "You must be Admin+. How many post files are missing, from the last check.", login: true, tag: "Media Assets") do
      param(:refresh, :boolean, "Clears the last check.")
      returns(:object) do
        field(:missing, :any)
        field(:backup_missing, :any)
        field(:errors, :any)
      end
      errors(403)
    end
    def show
      authorize(MediaAsset, :show_statuses?)
      PostFilesStatus.clear_cache if params[:refresh].to_s.truthy?
      if PostFilesStatus.cached?
        @status = PostFilesStatus.get_cached
      else
        @status = nil
      end
      respond_with(PostFilesStatus)
    end

    openapi("Check Post Files", "You must be Admin+. Checks every post for missing files, in the background.", tag: "Media Assets") do
      returns(204)
      errors(403)
    end
    def update
      authorize(MediaAsset, :queue_statuses?)
      PostFilesStatus.queue
      respond_to do |format|
        format.html { redirect_back_or_to(media_asset_status_path) }
        format.json
      end
    end
  end
end
