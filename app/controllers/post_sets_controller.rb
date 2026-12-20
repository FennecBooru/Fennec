# frozen_string_literal: true

class PostSetsController < ApplicationController
  openapi_skip(:maintainers, :post_list)

  requires_feature(:post_sets)
  before_action(:ensure_lockdown_disabled, except: %i[index show])
  respond_to(:html, :json)

  openapi("Search Post Sets") do
    search(PostSet) do
      field(:post_id, :integer)
      field(:maintainer_id, :integer, "Ignored if post_id is used.")
    end
    returns([PostSet])
  end
  def index
    authorize(PostSet)
    sp = search_params(PostSet)
    @post_sets = PostSet.visible(CurrentUser.user)
    if sp[:post_id].present?
      @post_sets = @post_sets.where_has_post(sp[:post_id].to_i)
    elsif sp[:maintainer_id].present?
      @post_sets = @post_sets.where_has_maintainer(sp[:maintainer_id].to_i)
    end

    @post_sets = @post_sets.html_includes(request, :creator)
                           .search_current(sp)
                           .paginate(params[:page], limit: params[:limit])

    respond_with(@post_sets)
  end

  openapi("Get Post Set") do
    returns(PostSet)
    errors(403, 404)
  end
  def show
    @post_set = authorize(PostSet.find(params[:id]))

    respond_with(@post_set)
  end

  def new
    @post_set = authorize(PostSet.new_with_current(:creator, permitted_attributes(PostSet)))
  end

  def edit
    @post_set = authorize(PostSet.find(params[:id]))
    respond_with(@post_set)
  end

  openapi("Create Post Set") do
    body(PostSet, required: %i[name shortname])
    returns(PostSet, status: 201)
    errors(403, 422)
  end
  def create
    @post_set = authorize(PostSet.new_with_current(:creator, permitted_attributes(PostSet)))
    @post_set.save
    notice(@post_set.valid? ? "Set created" : @post_set.errors.full_messages.join("; "))
    respond_with(@post_set)
  end

  openapi("Edit Post Set") do
    body(PostSet)
    returns(204)
    errors(403, 404, 422)
  end
  def update
    @post_set = authorize(PostSet.find(params[:id]))
    @post_set.update_with_current(:updater, permitted_attributes(@post_set))
    notice(@post_set.valid? ? "Set updated" : @post_set.errors.full_messages.join("; "))
    respond_with(@post_set)
  end

  def maintainers
    @post_set = authorize(PostSet.find(params[:id]))
  end

  def post_list
    @post_set = authorize(PostSet.find(params[:id]))
  end

  openapi("Update Post Set Posts") do
    body { field(:post_ids_string, :string, "Space separated list of post IDs, replaces the current ones.", required: true) }
    returns(PostSet)
    errors(403, 404, 422)
  end
  def update_posts
    @post_set = authorize(PostSet.find(params[:id]))
    @post_set.update_with_current(:updater, update_posts_params)
    notice(@post_set.valid? ? "Set posts updated" : @post_set.errors.full_messages.join("; "))
    respond_with(@post_set, status: 200) do |format|
      format.html { redirect_back_or_to(post_list_post_set_path(@post_set)) }
    end
  end

  openapi("Delete Post Set") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @post_set = authorize(PostSet.find(params[:id]))
    @post_set.destroy_with_current(:destroyer)
    respond_with(@post_set)
  end

  openapi("List Post Sets For Select", "The sets you can add posts to, as pairs of the name and ID.", login: true) do
    returns(:object) do
      field(:Owned, [[:any]])
      field(:Maintained, [[:any]])
    end
    errors(403)
  end
  def for_select
    owned = authorize(PostSet).owned_by(CurrentUser.user).order(:name)
    maintained = PostSet.active_maintainer(CurrentUser.user).order(:name)

    @for_select = {
      "Owned"      => owned.map { |x| [x.name.tr("_", " ").truncate(35), x.id] },
      "Maintained" => maintained.map { |x| [x.name.tr("_", " ").truncate(35), x.id] },
    }

    render(json: @for_select)
  end

  openapi("Add Posts To Post Set") do
    body { field(:post_ids, [:integer], required: true) }
    returns(PostSet)
    errors(403, 404, 422)
  end
  def add_posts
    @post_set = authorize(PostSet.find(params[:id]))
    @post_set.add(add_remove_posts_params.map(&:to_i))
    @post_set.save
    respond_with(@post_set, status: 200)
  end

  openapi("Remove Posts From Post Set") do
    body { field(:post_ids, [:integer], required: true) }
    returns(PostSet)
    errors(403, 404, 422)
  end
  def remove_posts
    @post_set = authorize(PostSet.find(params[:id]))
    @post_set.remove(add_remove_posts_params.map(&:to_i))
    @post_set.save
    respond_with(@post_set, status: 200)
  end

  openapi("Clear Post Set Indexing Notice", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def clear_indexing
    @post_set = authorize(PostSet.find(params[:id]))
    @post_set.update_column(:is_indexing, false)
    notice("Indexing notice cleared")
    respond_with(@post_set, status: 200) do |format|
      format.html { redirect_back_or_to(post_set_path(@post_set)) }
    end
  end

  openapi("Revert Post Set") do
    param(:version_id, :integer, "The version ID to revert to.", required: true)
    returns(204)
    errors(403, 404, 422)
  end
  def revert
    @post_set = authorize(PostSet.find(params[:id]))
    @version = @post_set.versions.find(params[:version_id])
    @post_set.revert_to!(@version, CurrentUser.user)
    notice(@post_set.errors.any? ? @post_set.errors.full_messages.join("; ") : "Set reverted")
    respond_with(@post_set, status: 200)
  end

  private

  def update_posts_params
    (params.extract!(:post_ids_string).presence || params.require(:post_set)).permit(:post_ids_string)
  end

  def add_remove_posts_params
    (params.extract!(:post_ids).presence || params.require(:post_set)).permit(post_ids: []).require(:post_ids)
  end

  def ensure_lockdown_disabled
    access_denied if Security::Lockdown.post_sets_disabled? && !CurrentUser.user.is_staff?
  end
end
