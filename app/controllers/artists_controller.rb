# frozen_string_literal: true

class ArtistsController < ApplicationController
  requires_feature(:artist_pages)
  before_action(:load_artist, only: %i[edit update destroy revert])
  respond_to(:html, :json)

  openapi("Search Artists") do
    search(Artist)
    returns([Artist]) { field(:urls, [ArtistUrl]) }
  end
  def index
    if params[:name].present?
      @artist = Artist.find_by(name: Artist.normalize_name(params[:id]))
      if @artist.nil?
        return redirect_to(show_or_new_artists_path(name: params[:id])) if request.format.html?
        raise(ActiveRecord::RecordNotFound)
      end
      redirect_to(artist_path(@artist))
    end
    @artists = authorize(Artist).includes(:urls)
                                .search_current(search_params(Artist))
                                .paginate(params[:page], limit: params[:limit])
    respond_with(@artists) do |format|
      format.json do
        render(json: @artists.to_json(include: %i[urls]))
        expires_in(params[:expiry].to_i.days) if params[:expiry]
      end
    end
  end

  openapi("Get Artist") do
    path(:id, %i[integer string], "The ID or name of the artist.")
    returns(Artist) do
      field(:urls, [ArtistUrl])
      field(:domains, [[:any]], "The most common domains in the sources of their posts, as pairs of the domain and how many there are.")
    end
    errors(404)
  end
  def show
    if params[:id] =~ /\A\d+\z/
      @artist = Artist.find(params[:id])
    else
      @artist = Artist.named(params[:id])
      unless @artist
        respond_to do |format|
          format.html do
            redirect_to(show_or_new_artists_path(name: params[:id]))
          end
          format.json do
            raise(ActiveRecord::RecordNotFound)
          end
        end
        return
      end
    end
    authorize(@artist)
    @post_set = PostSets::Post.new(@artist.name, 1, limit: 10, current_user: CurrentUser.user)
    respond_with(@artist, methods: %i[domains], include: %i[urls])
  end

  def new
    @artist = authorize(Artist.new_with_current(:creator, permitted_attributes(Artist)))
    respond_with(@artist)
  end

  def edit
    authorize(@artist)
    respond_with(@artist)
  end

  openapi("Create Artist", <<~TEXT) do
    `other_names` & `urls` are silently truncated to 25 entries.
    `notes` is silently truncated to the wiki page limit.
    Individual `other_names` are silently truncated to 100 characters.
  TEXT
    body(Artist, required: %i[name]) do
      field(:other_names_string, :string, "Space separated list of other names. Mutually exclusive with other_names.")
      field(:url_string, :string, "The URLs, one per line.")
      field(:notes, :string)
    end
    returns(Artist, status: 201)
    errors(403, 422)
  end
  def create
    pparams = permitted_attributes(Artist)
    url_string = pparams.delete(:url_string)
    @artist = authorize(Artist.new_with_current(:creator, pparams))
    # FIXME: This is a hack on top of a hack to ensure all of the other attributes are set before url_string to ensure there are no race conditions
    @artist.url_string = url_string unless url_string.nil?
    @artist.save
    respond_with(@artist)
  end

  openapi("Edit Artist", <<~TEXT) do
    If an artist is locked, you must be Janitor+ to edit them.
    `other_names` & `urls` are silently truncated to 25 entries.
    `notes` is silently truncated to the wiki page limit.
    Individual `other_names` are silently truncated to 100 characters.
  TEXT
    path(:id, %i[integer string], "The ID or name of the artist.")
    body(Artist) do
      field(:other_names_string, :string, "Space separated list of other names. Mutually exclusive with other_names.")
      field(:url_string, :string, "The URLs, one per line.")
      field(:notes, :string)
    end
    returns(204)
    errors(403, 404, 422)
  end
  def update
    authorize(@artist).update_with_current(:updater, permitted_attributes(@artist))
    notice(@artist.valid? ? "Artist updated" : @artist.errors.full_messages.join("; "))
    respond_with(@artist)
  end

  openapi("Delete Artist", "You must be Admin+.") do
    path(:id, %i[integer string], "The ID or name of the artist.")
    returns(204)
    errors(403, 404)
  end
  def destroy
    authorize(@artist).destroy_with_current(:destroyer)
    respond_with(@artist) do |format|
      format.html do
        redirect_to(artists_path, notice: @artist.destroyed? ? "Artist deleted" : @artist.errors.full_messages.join("; "))
      end
    end
  end

  openapi("Revert Artist", "If an artist is locked, you must be Janitor+ to revert them.") do
    path(:id, %i[integer string], "The ID or name of the artist.")
    param(:version_id, :integer, "The version ID to revert to.", required: true)
    returns(204)
    errors(403, 404, 422)
  end
  def revert
    authorize(@artist)
    @version = @artist.versions.find(params[:version_id])
    @artist.revert_to!(@version, CurrentUser.user)
    respond_with(@artist)
  end

  def show_or_new
    @artist = authorize(Artist).named(params[:name])
    if @artist
      redirect_to(artist_path(@artist))
    else
      @artist = Artist.new(name: Artist.normalize_name(params[:name] || ""))
      @post_set = PostSets::Post.new(@artist.name, 1, limit: 10, current_user: CurrentUser.user)
      respond_with(@artist)
    end
  end

  private

  def load_artist
    if params[:id] =~ /\A\d+\z/
      @artist = Artist.find(params[:id])
    else
      @artist = Artist.named(params[:id])
      raise(ActiveRecord::RecordNotFound) if @artist.blank?
    end
  end
end
