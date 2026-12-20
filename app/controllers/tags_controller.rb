# frozen_string_literal: true

class TagsController < ApplicationController
  requires_feature(:tag_following, only: %i[followed followers follow unfollow])
  before_action(:load_tag, except: %i[index preview meta_search followed])
  respond_to(:html, :json)

  openapi("Search Tags") do
    search(Tag) { field(:hide_empty, :boolean, "Defaults to true.") }
    returns([Tag])
  end
  def index
    @tags = authorize(Tag).search_current(search_params(Tag))
                          .paginate(params[:page], limit: params[:limit])
    respond_with(@tags)
  end

  openapi("Preview Tags", "Shows what will be added by aliases and implications.", login: true) do
    param(:tags, :string, "Separate multiple with spaces.", required: true)
    returns([:object]) do
      field(:a, :string, "The name of the tag, or the antecedent.")
      field(:b, :string, "The consequent. Not included for tags.", required: false)
      field(:type, :string, enum: %w[tag alias implication])
      field(:tagTypeA, :integer, "The category ID of a, if it exists.", nullable: true)
      field(:tagTypeB, :integer, "The category ID of b, if it exists.", nullable: true, required: false)
    end
    errors(403)
  end
  def preview
    authorize(Tag)
    @preview = TagsPreview.new(tags: params[:tags] || "")
    respond_to do |format|
      format.json do
        render(json: @preview.serializable_hash)
      end
    end
  end

  openapi("Search Tags, Aliases, And Implications") do
    param(:name, :string, required: true)
    returns(:object) do
      field(:search, :string)
      field(:tags, [Tag], required: false)
      field(:tag_aliases, [TagAlias], required: false)
      field(:tag_implications, [TagImplication], required: false)
    end
  end
  def meta_search
    authorize(Tag)
    @meta_search = MetaSearches::Tag.new(params)
    @meta_search.load_all
    respond_with(@meta_search)
  end

  openapi("List Followed Tags", "If the user has privacy mode enabled, you must be them or Moderator+.", login: true) do
    param(:user_id, :integer, "Defaults to you.")
    paginated
    returns([Tag])
    errors(403, 404)
  end
  def followed
    authorize(Tag)
    @user = User.find(params[:user_id] || CurrentUser.user.id)
    raise(User::PrivacyModeError) if @user.hide_followed_tags?(CurrentUser.user)

    @followed_tags = @user.followed_tags.includes(:tag)
                          .search_current(search_params(Tag))
                          .paginate(params[:page], limit: params[:limit])
    respond_with(@followed_tags.map(&:tag))
  end

  openapi("List Tag Followers", "Users with privacy mode enabled are only included for Moderator+.", login: true) do
    paginated
    returns([spec.ref(:schemas, :User)])
    errors(403, 404)
  end
  def followers
    @tag = authorize(Tag.find(params[:id]))
    query = User.joins(:followed_tags)
    unless CurrentUser.user.is_moderator?
      query = query.without_preference(:enable_privacy_mode).or(query.where("tag_followers.user_id": CurrentUser.user.id))
    end
    query = query.where("tag_followers.tag_id": @tag.id)
    query = query.order("users.name": :asc)
    @users = query.paginate(params[:page], limit: params[:limit])
    respond_with(@users)
  end

  openapi("Get Tag") do
    path(:id, %i[integer string], "The ID or name of the tag.")
    returns(Tag)
    errors(404)
  end
  def show
    authorize(@tag)
    respond_with(@tag)
  end

  def edit
    authorize(@tag)
    respond_with(@tag)
  end

  openapi("Edit Tag", "Some tags can only be edited by staff.") do
    path(:id, %i[integer string], "The ID or name of the tag.")
    body(Tag) { field(:reason, :string) }
    returns(204)
    errors(403, 404, 422)
  end
  def update
    authorize(@tag)
    @tag.update_with_current(:updater, permitted_attributes(@tag))
    respond_with(@tag)
  end

  openapi("Correct Tag", "You must be Janitor+. Fixes the post count and category.") do
    returns(204)
    errors(403, 404)
  end
  def correct
    authorize(Tag)
    @correction = TagCorrection.new(params[:id])
    @correction.fix!

    respond_to do |format|
      format.html { redirect_back_or_to(tags_path(search: { name_matches: @correction.tag.name, hide_empty: "no" }), notice: "Tag will be fixed in a few seconds") }
      format.json
    end
  end

  openapi("Follow Tag", "Aliased tags can't be followed.") do
    path(:id, %i[integer string], "The ID or name of the tag.")
    returns(204)
    errors(400, 403, 404)
  end
  def follow
    @follower = authorize(@tag).follow!(CurrentUser.user)
    respond_with(@follower) do |format|
      format.html { redirect_back_or_to(tag_path(@tag), notice: "#{@tag.name} added to followed tags") }
    end
  rescue TagFollower::AliasedTagError
    respond_to do |format|
      format.html { redirect_back_or_to(tag_path(@tag), notice: "You cannot follow aliased tags") }
      format.json { render_expected_error(400, "You cannot follow aliased tags.") }
    end
  end

  openapi("Unfollow Tag") do
    path(:id, %i[integer string], "The ID or name of the tag.")
    returns(204)
    errors(403, 404)
  end
  def unfollow
    @follower = authorize(@tag).unfollow!(CurrentUser.user)
    respond_with(@follower) do |format|
      format.html { redirect_back_or_to(tag_path(@tag), notice: "#{@tag.name} removed from followed tags") }
    end
  end

  private

  def load_tag
    if params[:id] =~ /\A\d+\z/
      @tag = Tag.find(params[:id])
    else
      @tag = Tag.find_by!(name: params[:id])
    end
  end
end
