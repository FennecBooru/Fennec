# frozen_string_literal: true

class TakedownsController < ApplicationController
  respond_to(:html, :json)
  requires_feature(:takedowns, hidden: true)
  before_action(:load_takedown, except: %i[index new create count_matching_posts])

  openapi("Search Takedowns") do
    search(Takedown)
    returns([Takedown])
  end
  def index
    @takedowns = authorize(Takedown).search_current(search_params(Takedown))
                                    .paginate(params[:page], limit: params[:limit])
    respond_with(@takedowns)
  end

  openapi("Get Takedown") do
    returns(Takedown)
    errors(404)
  end
  def show
    authorize(@takedown)
    @show_instructions = (CurrentUser.ip_addr == @takedown.creator_ip_addr) || (@takedown.vericode == params[:code])
    respond_with(@takedown)
  end

  def new
    @takedown = authorize(Takedown.new_with_current(:creator, permitted_attributes(Takedown)))
    respond_with(@takedown)
  end

  def edit
    authorize(@takedown)
  end

  openapi("Create Takedown", login: false) do
    body(Takedown, required: %i[email reason])
    returns(Takedown, status: 201)
    errors(403, 422)
  end
  def create
    @takedown = authorize(Takedown.new_with_current(:creator, permitted_attributes(Takedown)))
    @takedown.save
    flash[:notice] = @takedown.errors.any? ? @takedown.errors.full_messages.join(". ") : "Takedown created"
    respond_with(@takedown) do |format|
      format.html { redirect_to(takedown_path(id: @takedown.id, code: @takedown.vericode)) if @takedown.errors.none? }
    end
  end

  openapi("Edit Takedown", "You must be Owner+.") do
    body do
      field(:takedown, :object) do
        field(:notes, :string, required: false)
        field(:reason_hidden, :boolean, required: false)
        field(:status, :string, required: false)
      end
      field(:takedown_posts, :object, "The IDs of the posts to delete, with `1` as the value. The others are kept.")
      field(:process_takedown, :boolean, "Deletes the posts and closes the takedown.")
      field(:delete_reason, :string)
    end
    returns(204)
    errors(403, 404, 422)
  end
  def update
    authorize(@takedown)
    @takedown.apply_posts(params[:takedown_posts])
    update_params = permitted_attributes(@takedown).slice(:notes, :reason_hidden, :status)

    if @takedown.update_with_current(:updater, update_params)
      flash[:notice] = "Takedown request updated"
      if params[:process_takedown].to_s.truthy?
        @takedown.process!(CurrentUser.user, params[:delete_reason])
      end
    end
    respond_with(@takedown)
  end

  openapi("Delete Takedown", "You must be Owner+.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    authorize(@takedown).destroy_with_current(:destroyer)
    respond_with(@takedown)
  end

  openapi("Add Posts To Takedown By IDs", "You must be Owner+.") do
    body { field(:post_ids, :string, "Separate multiple with spaces.", required: true) }
    returns(:object) do
      field(:added_count, :integer)
      field(:added_post_ids, [:integer])
    end
    errors(403, 404)
  end
  def add_by_ids
    added = authorize(@takedown).add_posts_by_ids!(params[:post_ids], CurrentUser.user)
    respond_with(@takedown) do |fmt|
      fmt.json do
        render(json: { added_count: added.size, added_post_ids: added })
      end
    end
  end

  openapi("Add Posts To Takedown By Tags", "You must be Owner+.") do
    body { field(:post_tags, :string, required: true) }
    returns(:object) do
      field(:added_count, :integer)
      field(:added_post_ids, [:integer])
    end
    errors(403, 404)
  end
  def add_by_tags
    added = authorize(@takedown).add_posts_by_tags!(params[:post_tags], CurrentUser.user)
    respond_with(@takedown) do |fmt|
      fmt.json do
        render(json: { added_count: added.size, added_post_ids: added })
      end
    end
  end

  openapi("Count Matching Posts", "You must be Owner+.") do
    body { field(:post_tags, :string, required: true) }
    returns(:object) { field(:matched_post_count, :integer) }
    errors(403)
  end
  def count_matching_posts
    authorize(Takedown)
    TagQuery.ensure_metatags_enabled!(params[:post_tags])
    post_count = Post.tag_match_system(params[:post_tags]).count_only
    render(json: { matched_post_count: post_count })
  end

  openapi("Remove Posts From Takedown By IDs", "You must be Owner+.") do
    body { field(:post_ids, :string, "Separate multiple with spaces.", required: true) }
    returns(204)
    errors(403, 404)
  end
  def remove_by_ids
    authorize(@takedown).remove_posts_by_ids!(params[:post_ids], CurrentUser.user)
  end

  private

  def load_takedown
    @takedown = Takedown.find(params[:id])
  end
end
