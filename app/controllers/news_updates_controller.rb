# frozen_string_literal: true

class NewsUpdatesController < ApplicationController
  respond_to(:html, :json)

  openapi("List News Updates") do
    paginated
    returns([NewsUpdate])
  end
  def index
    @news_updates = authorize(NewsUpdate).html_includes(request, :creator)
                                         .order(id: :desc)
                                         .paginate(params[:page], limit: params[:limit])
    respond_with(@news_updates)
  end

  def new
    @news_update = authorize(NewsUpdate.new_with_current(:creator))
    respond_with(@news_update)
  end

  def edit
    @news_update = authorize(NewsUpdate.find(params[:id]))
    respond_with(@news_update)
  end

  openapi("Create News Update", "You must be Admin+.") do
    body(NewsUpdate, required: %i[message])
    returns(NewsUpdate, status: 201)
    errors(403, 422)
  end
  def create
    @news_update = authorize(NewsUpdate.new_with_current(:creator, permitted_attributes(NewsUpdate)))
    with_idempotency_token(NewsUpdate) { @news_update.save }
    respond_with(@news_update, location: news_updates_path)
  end

  openapi("Edit News Update", "You must be Admin+.") do
    body(NewsUpdate)
    returns(204)
    errors(403, 404, 422)
  end
  def update
    @news_update = authorize(NewsUpdate.find(params[:id]))
    @news_update.update_with_current(:updater, permitted_attributes(@news_update))
    respond_with(@news_update, location: news_updates_path)
  end

  openapi("Delete News Update", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @news_update = authorize(NewsUpdate.find(params[:id]))
    @news_update.destroy_with_current(:destroyer)
    respond_with(@news_update, &:js)
  end
end
