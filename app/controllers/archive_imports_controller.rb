# frozen_string_literal: true

class ArchiveImportsController < ApplicationController
  respond_to(:html, :json)
  before_action(:load_import, only: %i[show retry])

  def index
    @imports = authorize(ArchiveImport).search_current(search_params(ArchiveImport)).paginate(params[:page], limit: params[:limit])
    respond_with(@imports)
  end

  def show
    authorize(@import)
    @items = @import.items.search_current(params.fetch(:search, {}).permit(:status, :path, :md5, :post_id, :e621_id)).includes(:post).paginate(params[:page], limit: params[:limit])
    respond_with(@import)
  end

  def new
    @import = authorize(ArchiveImport.new)
  end

  def create
    @import = authorize(ArchiveImport.new_with_current(:creator, permitted_attributes(ArchiveImport)))
    @import.save
    @import.queue if @import.persisted?
    respond_with(@import)
  end

  def retry
    authorize(@import)
    @import.retry!
    notice("Import queued")
    respond_with(@import, location: archive_import_path(@import))
  end

  private

  def load_import
    @import = ArchiveImport.find(params[:id])
  end
end
