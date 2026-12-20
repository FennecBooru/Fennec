# frozen_string_literal: true

class StaffFilesController < ApplicationController
  respond_to(:html, :json)

  def index
    @staff_files = authorize(StaffFile).with_assets.html_includes(request, :creator)
                                       .search_current(search_params(StaffFile))
                                       .paginate(params[:page], limit: params[:limit])
    respond_with(@staff_files)
  end

  def show
    @staff_file = authorize(StaffFile.with_assets.find(params[:id]))
    respond_with(@staff_file)
  end

  def new
    @staff_file = authorize(StaffFile.new_with_current(:creator, permitted_attributes(StaffFile)))
    respond_with(@staff_file)
  end

  def edit
    @staff_file = authorize(StaffFile.find(params[:id]))
    respond_with(@staff_file)
  end

  def create
    @staff_file = authorize(StaffFile.new_with_current(:creator, permitted_attributes(StaffFile)))
    @staff_file.save
    respond_with(@staff_file)
  end

  def update
    @staff_file = authorize(StaffFile.find(params[:id]))
    @staff_file.update_with_current(:updater, permitted_attributes(@staff_file))
    respond_with(@staff_file)
  end

  def destroy
    @staff_file = authorize(StaffFile.find(params[:id]))
    @staff_file.destroy_with_current(:destroyer)
    notice("File deleted")
    respond_with(@staff_file)
  end
end
