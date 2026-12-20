# frozen_string_literal: true

class NotesController < ApplicationController
  requires_feature(:notes)
  respond_to(:html, :json, :js)

  def search
  end

  openapi("Search Notes") do
    search(Note)
    returns([Note])
  end
  def index
    @notes = authorize(Note).html_includes(request, :creator)
                            .search_current(search_params(Note))
                            .paginate(params[:page], limit: params[:limit])
    respond_with(@notes) do |format|
      format.html { @notes = @notes.includes(:creator) }
    end
  end

  openapi("Get Note") do
    returns(Note)
    errors(404)
  end
  def show
    @note = authorize(Note.find(params[:id]))
    respond_with(@note) do |format|
      format.html { redirect_to(post_path(@note.post, anchor: "note-#{@note.id}")) }
    end
  end

  openapi("Create Note") do
    body(Note, required: %i[post_id x y width height body]) { field(:html_id, :string, "Returned in the response, for finding the note on the page.") }
    returns(Note) { field(:html_id, :string, nullable: true) }
    errors(403, 422 => :MessageError)
  end
  def create
    @note = authorize(Note.new_with_current(:creator, permitted_attributes(Note)))
    @note.save
    respond_with(@note) do |fmt|
      fmt.json do
        if @note.errors.any?
          render_expected_error(422, note.errors.full_messages.join("; "))
        else
          render(json: @note.to_json(methods: %i[html_id]))
        end
      end
    end
  end

  openapi("Edit Note") do
    body(Note)
    returns(Note)
    errors(403, 404, 422 => :MessageError)
  end
  def update
    @note = authorize(Note.find(params[:id]))
    @note.update_with_current(:updater, permitted_attributes(@note))
    respond_with(@note) do |format|
      format.json do
        if @note.errors.any?
          render_expected_error(422, @note.errors.full_messages.join("; "))
        else
          render(json: @note.to_json)
        end
      end
    end
  end

  openapi("Delete Note") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @note = authorize(Note.find(params[:id]))
    @note.soft_delete_with_current(:updater)
    respond_with(@note)
  end

  openapi("Revert Note") do
    param(:version_id, :integer, "The version ID to revert to.", required: true)
    returns(204)
    errors(403, 404, 422)
  end
  def revert
    @note = authorize(Note.find(params[:id]))
    @version = @note.versions.find(params[:version_id])
    @note.revert_to!(@version, CurrentUser.user)
    respond_with(@note)
  end
end
