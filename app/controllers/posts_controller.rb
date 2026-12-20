# frozen_string_literal: true

class PostsController < ApplicationController
  openapi_skip(:delete, :frame, :uploaders)

  requires_feature(:favorites, only: %i[favorites favorite unfavorite])
  respond_to(:html, :json)
  before_action(:ensure_lockdown_disabled, except: %i[index count show show_seq random uploaders search search_definitions])
  # Combining if: with only: here would NOT AND them - only:/except: attach as their own
  # independent "unless" condition alongside if:, so `only: %i[search]` alone would skip CSRF
  # for every request to :search regardless of format. The action check has to live inside the
  # if: proc itself instead.
  skip_forgery_protection(if: -> { action_name == "search" && request.post? && request.format.json? })

  openapi("Search Posts") do
    param(:tags, :string, "A search, like on the site.")
    param(:md5, :string, "Finds the post with this MD5. Returns a list with one post.")
    paginated
    returns([Post])
    errors(404, 410, 422 => :MessageError)
  end
  def index
    if params[:md5].present?
      @post = authorize(Post.joins(:media_asset).find_by!("upload_media_assets.md5": params[:md5]))
      respond_with(@post) do |format|
        format.html { redirect_to(@post) }
        format.json { render(json: [@post].to_json) }
      end
    else
      authorize(Post)
      @post_set = PostSets::Post.new(tag_query, params[:page], limit: params[:limit], random: params[:random], current_user: CurrentUser.user)
      @post_set.load_view_counts! # force load view counts all at once
      @votes = PostVote.where(user_id: CurrentUser.user.id, post_id: @post_set.posts.map(&:id))
      @posts = PostsDecorator.decorate_collection(@post_set.posts)
      respond_with(@posts) do |format|
        format.json do
          render(json: @post_set.api_posts)
        end
        format.atom
      end
    end
  end

  openapi("Build Post Search", "Turns the values of the advanced search form into a search.", verb: :post) do
    body { field(:search, :object, "The values of the form, see search definitions.") }
    returns(:object) { field(:tags, :string) }
  end
  def search
    authorize(Post)

    if request.post?
      @tags = PostSearch::QueryBuilder.build(params[:search])
      respond_to do |format|
        format.html { redirect_to(posts_path(tags: @tags)) }
        format.json { render(json: { tags: @tags }) }
      end
    else
      @search_form = PostSearch::FormParser.parse(params[:tags])
      respond_to do |format|
        format.html
        format.json { render(json: @search_form) }
      end
    end
  end

  # The PostSearch::Fields DSL itself, for API/script consumers building their own search UI.
  openapi("List Post Search Definitions", "The fields of the advanced search form.") do
    returns(:object) do
      field(:categories, [:any])
      field(:fields, [:any])
    end
  end
  def search_definitions
    authorize(Post, :search?)
    render(json: { categories: PostSearch::Fields.categories, fields: PostSearch::Fields.fields.map(&:to_h) })
  end

  openapi("Get Post") do
    returns(Post)
    errors(403, 404)
  end
  def show
    @post = authorize(Post.find(params[:id]))

    raise(User::PrivilegeError, "Post unavailable") unless Security::Lockdown.post_visible?(@post, CurrentUser.user)

    include_deleted = @post.is_deleted? || (@post.parent_id.present? && @post.parent.is_deleted?) || CurrentUser.user.is_approver?
    @parent_post_set = PostSets::PostRelationship.new(@post.parent_id, include_deleted: include_deleted, want_parent: true, current_user: CurrentUser.user)
    @children_post_set = PostSets::PostRelationship.new(@post.id, include_deleted: include_deleted, want_parent: false, current_user: CurrentUser.user)
    @comment_votes = {}
    @comment_votes = CommentVote.for_comments_and_user(@post.comments.visible(CurrentUser.user).map(&:id), CurrentUser.user.id) if request.format.html? && Feature.enabled?(:comments)

    respond_with(@post)
  end

  openapi("Get Next Or Previous Post", "The post after or before this one in a search.") do
    param(:seq, :string, enum: %w[next prev], default: "next")
    param(:tags, :string, "The search.")
    returns(Post)
    errors(404)
  end
  def show_seq
    authorize(Post)
    @post = PostSearchContext.new(params, CurrentUser.user).post
    include_deleted = @post.is_deleted? || (@post.parent_id.present? && @post.parent.is_deleted?) || CurrentUser.user.is_approver?
    @parent_post_set = PostSets::PostRelationship.new(@post.parent_id, include_deleted: include_deleted, want_parent: true, current_user: CurrentUser.user)
    @children_post_set = PostSets::PostRelationship.new(@post.id, include_deleted: include_deleted, want_parent: false, current_user: CurrentUser.user)
    @comment_votes = {}
    @comment_votes = CommentVote.for_comments_and_user(@post.comments.visible(CurrentUser.user).map(&:id), CurrentUser.user.id) if request.format.html? && Feature.enabled?(:comments)
    @fixup_post_url = true

    respond_with(@post) do |fmt|
      fmt.html { render("posts/show") }
    end
  end

  openapi("Edit Post") do
    body(Post) do
      field(:tag_string, :string, "Replaces all tags.")
      field(:old_tag_string, :string, "The tags before your edits, used to merge them with edits made at the same time.")
      field(:tag_string_diff, :string, "Tags to add, or remove with a minus. Used instead of tag_string.")
      field(:source, :string, "Replaces all sources, one per line.")
      field(:old_source, :string, "The sources before your edits, used to merge them with edits made at the same time.")
      field(:source_diff, :string, "Sources to add, or remove with a minus. Used instead of source.")
      field(:old_parent_id, :integer)
      field(:old_description, :string)
      field(:edit_reason, :string)
      field(:old_rating, :string)
      field(:ungrouped_tag_string, :string, "The tags that aren't in a character group.")
      field(:character_groups_attributes, [:object]) do
        field(:characters, [:string])
        field(:tags, [:string])
      end
      field(:hide_from_anonymous, :boolean)
      field(:hide_from_search_engines, :boolean)
    end
    returns(Post)
    errors(403, 404, 422 => :MessageError)
  end
  def update
    @post = authorize(Post.find(params[:id]))
    ensure_can_edit(@post)

    pparams = permitted_attributes(@post)
    pparams.delete(:tag_string) if pparams[:tag_string_diff].present?
    pparams.delete(:source) if pparams[:source_diff].present?
    @post.update_with_current(:updater, pparams)
    respond_with_post_after_update(@post)
  end

  openapi("Revert Post") do
    param(:version_id, :integer, "The version ID to revert to.", required: true)
    returns(204)
    errors(403, 404, 422)
  end
  def revert
    @post = authorize(Post.find(params[:id]))
    ensure_can_edit(@post)
    @version = @post.versions.find(params[:version_id])

    @post.revert_to!(@version, CurrentUser.user)

    respond_with(@post, &:js)
  end

  openapi("Copy Notes To Post") do
    param(:other_post_id, :integer, "The ID of the post to copy the notes to.", required: true)
    returns(204)
    returns(:object, "Error", status: 400) do
      field(:success, :boolean, enum: [false])
      field(:reason, :string)
    end
    errors(403, 404)
  end
  def copy_notes
    @post = authorize(Post.find(params[:id]))
    ensure_can_edit(@post)
    @other_post = Post.find(params[:other_post_id].to_i)
    raise(User::PrivilegeError, "post ##{@other_post.id} is edit restricted") unless policy(@other_post).min_level?
    @post.copy_notes_to(@other_post, CurrentUser.user)

    if @post.errors.any?
      @error_message = @post.errors.full_messages.join("; ")
      render(json: { success: false, reason: @error_message }.to_json, status: :bad_request)
    else
      head(:no_content)
    end
  end

  openapi("Count Posts") do
    param(:tags, :string, "The search to count.")
    returns(:object) do
      field(:count, :integer)
      field(:capped, :boolean, "If there were too many to count exactly.")
    end
  end
  def count
    authorize(Post, :index?)
    search = Post.tag_match_current(params[:tags].to_s)
    count = search.count_only(max_count: (AdminConfig.instance.max_numbered_pages * AdminConfig.instance.max_per_page) + 1)
    render(json: { count: count, capped: search.count_capped? })
  end

  openapi("Get Random Post") do
    param(:tags, :string, "Only include posts in this search.")
    returns(Post)
    errors(404)
  end
  def random
    authorize(Post)
    tags = params[:tags] || ""
    @post = Post.tag_match_current("#{tags} order:random").limit(1).first
    raise(ActiveRecord::RecordNotFound) if @post.nil?
    respond_with(@post) do |format|
      format.html { redirect_to(post_path(@post, tags: params[:tags])) }
    end
  end

  openapi("Mark Post As Translated") do
    body(Post) do
      field(:translation_check, :boolean, "Adds or removes the translation_check tag.")
      field(:partially_translated, :boolean, "Adds or removes the partially_translated tag.")
    end
    returns(Post)
    errors(403, 404, 422 => :MessageError)
  end
  def mark_as_translated
    @post = authorize(Post.find(params[:id]))
    ensure_can_edit(@post)
    @post.mark_as_translated(permitted_attributes(@post))
    respond_with_post_after_update(@post)
  end

  openapi("Update Post In Eris", "Updates the post in the similar image search.", path: "/posts/{id}/update_eris") do
    returns(Post)
    errors(403, 404)
  end
  def update_eris
    @post = authorize(Post.find(params[:id]))
    @post.update_eris_async
    respond_with_post_after_update(@post)
  end

  def delete
    @post = authorize(Post.find(params[:id]))
    @reason = @post.suggested_deletion_reason
  end

  openapi("Delete Post", "You must be able to approve posts.") do
    param(:reason, :string, "Needed if the post isn't flagged.")
    param(:move_favorites, :boolean, "Moves the favorites to the parent.")
    param(:copy_sources, :boolean, "Copies the sources to the parent.")
    param(:copy_tags, :boolean, "Copies the tags to the parent.")
    returns(204)
    errors(403, 404)
  end
  def destroy
    @post = authorize(Post.find(params[:id]))
    if params[:commit] != "Cancel"
      if @post.delete!(CurrentUser.user, params[:reason], move_favorites: params[:move_favorites]&.truthy?)
        @post.copy_sources_to_parent if params[:copy_sources]&.truthy?
        @post.copy_tags_to_parent if params[:copy_tags]&.truthy?
        @post.parent.save if params[:copy_tags]&.truthy? || params[:copy_sources]&.truthy?
      elsif request.format.html?
        notice(@post.errors.full_messages.join("; "))
      end
    end
    respond_with(@post) do |format|
      format.html { redirect_to(post_path(@post)) }
    end
  end

  openapi("Undelete Post", "You must be able to approve posts.") do
    returns(204)
    errors(403, 404)
  end
  def undelete
    @post = authorize(Post.find(params[:id]))
    appeal = @post.is_appealed?
    @post.undelete!(CurrentUser.user)
    if appeal && request.format.html?
      notice("Post appeal accepted")
      return redirect_back_or_to(post_path(@post))
    end
    respond_with(@post)
  end

  openapi("Finish In Progress Post") do
    returns(204)
    errors(403, 404)
  end
  def finish_in_progress
    @post = authorize(Post.find(params[:id]))
    @post.finish_in_progress!(CurrentUser.user)
    respond_with(@post)
  end

  openapi("Expunge Post", "You must be able to approve posts, and be Admin+. This deletes the files and can't be undone.") do
    param(:reason, :string)
    returns(204)
    errors(403, 404)
  end
  def expunge
    @post = authorize(Post.find(params[:id]))
    @post.expunge!(CurrentUser.user, reason: params[:reason])
    respond_with(@post)
  end

  openapi("Regenerate Post Thumbnails", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def regenerate_thumbnails
    @post = authorize(Post.find(params[:id]))
    raise(User::PrivilegeError, "Cannot regenerate variants on deleted images") if @post.is_deleted?
    @post.regenerate_image_variants
    respond_with(@post)
  end

  openapi("Regenerate Post Videos", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def regenerate_videos
    @post = authorize(Post.find(params[:id]))
    raise(User::PrivilegeError, "Cannot regenerate variants on deleted images") if @post.is_deleted?
    @post.regenerate_video_variants
    respond_with(@post)
  end

  openapi("Regenerate Post Audio Track", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def regenerate_audio_track
    @post = authorize(Post.find(params[:id]))
    raise(User::PrivilegeError, "Cannot regenerate audio on deleted posts") if @post.is_deleted?
    raise(User::PrivilegeError, "Post is not a video") unless @post.is_video?
    @post.regenerate_default_audio_track!
    respond_with(@post)
  end

  def approve
    @post = authorize(Post.find(params[:id]))
    if @post.is_approvable?(CurrentUser.user)
      @post.approve!(CurrentUser.user)
      respond_to do |format|
        format.json
      end
    elsif @post.approver.present?
      flash[:notice] = "Post is already approved"
      render_expected_error(400, "Post is already approved") if request.format.json?
    else
      flash[:notice] = "You can't approve this post"
      render_expected_error(400, "You can't approve this post") if request.format.json?
    end
  end

  def unapprove
    @post = authorize(Post.find(params[:id]))
    if @post.is_unapprovable?(CurrentUser.user)
      @post.unapprove!(CurrentUser.user)
      respond_with(nil)
    else
      flash[:notice] = "You can't unapprove this post"
      render_expected_error(400, "You can't unapprove this post") if request.format.json?
    end
  end

  def uploaders
    @relation = authorize(Post).pending.search_uploaders(search_params(Post), CurrentUser.user).group(:uploader_id).reorder("COUNT(posts.uploader_id) DESC").paginate(params[:page], limit: params[:limit] || 20)
    @counts = @relation.count
    @users = User.where(id: @counts.keys)
  end

  openapi("Add Post To Pool") do
    param(:pool_id, :integer, "The ID of the pool to add the post to. Mutually exclusive with pool_name.")
    param(:pool_name, :string, "The name of the pool to add the post to. Mutually exclusive with pool_id.")
    returns(Pool, status: 201)
    errors(403, 404, 422)
  end
  def add_to_pool
    @post = authorize(Post.find(params[:id]))
    if params[:pool_id].present?
      @pool = Pool.find(params[:pool_id])
    else
      @pool = Pool.find_by!(name: params[:pool_name])
    end

    @pool.with_lock do
      @pool.add!(@post, CurrentUser.user)
      @pool.save
    end
    append_pool_to_session(@pool)
    respond_with(@pool, location: post_path(@post))
  end

  openapi("Remove Post From Pool") do
    param(:pool_id, :integer, "The ID of the pool to remove the post from. Mutually exclusive with pool_name.")
    param(:pool_name, :string, "The name of the pool to remove the post from. Mutually exclusive with pool_id.")
    returns(Pool, status: 201)
    errors(403, 404, 422)
  end
  def remove_from_pool
    @post = authorize(Post.find(params[:id]))
    if params[:pool_id].present?
      @pool = Pool.find(params[:pool_id])
    else
      @pool = Pool.find_by!(name: params[:pool_name])
    end

    @pool.with_lock do
      @pool.remove!(@post, CurrentUser.user)
      @pool.save
    end
    respond_with(@pool, location: post_path(@post))
  end

  def favorites
    @post = authorize(Post.find(params[:id]))
    query = User.joins(:favorites)
    unless CurrentUser.user.is_moderator?
      query = query.without_preference(:enable_privacy_mode).or(query.where(favorites: { user_id: CurrentUser.user.id }))
    end
    query = query.where(favorites: { post_id: @post.id })
    query = query.order("users.name asc")
    @users = query.paginate(params[:page], limit: params[:limit])
  end

  def frame
    post = Post.find(params[:id])
    frame = params[:frame].to_i
    return render_expected_error(400, "Invalid frame", format: :json) if params[:frame].blank?
    post.thumbnail_frame = frame
    if post.invalid?
      return render_expected_error(400, post.errors.full_messages.join("; "), format: :json)
    end
    path = post.file { |f| VideoResizer.extract_frame(f.path, frame) }
    File.open(path, "r") do |file|
      send_data(file.read, type: "image/webp", disposition: "inline")
    end
    File.delete(path)
  end

  openapi("Check Post For AI", "You must be able to approve posts. The result is shown on the page it redirects to.") do
    returns(302, "Redirects back, even for JSON")
    errors(403, 404)
  end
  def ai_check
    @post = authorize(Post.find(params[:id]))
    @post.ai_check! => { score:, reason: }
    if score < AdminConfig.ai_confidence_threshold
      notice("Post is not AI")
    else
      notice("Post is AI: #{reason} (score: #{score})  ")
    end
    redirect_back_or_to(post_path(@post))
  end

  openapi("Favorite Post") do
    param(:upvote, :boolean, "Also upvotes the post.")
    returns(Favorite, status: 201)
    errors(403, 404, 422 => :MessageError)
  end
  def favorite
    @post = authorize(Post.find(params[:id]))
    fav = FavoriteManager.add!(user: CurrentUser.user, post: @post)
    if params[:upvote].to_s.truthy?
      VoteManager::Posts.vote!(user: CurrentUser.user, ip_addr: CurrentUser.ip_addr, post: @post, score: 1)
      fav.reload
    end

    respond_with(fav) do |format|
      format.html { render_favorite_response }
    end
  rescue Favorite::Error, ActiveRecord::RecordInvalid => e
    render_expected_error(422, e.message, format: :json)
  end

  openapi("Unfavorite Post") do
    returns(Post, status: 201)
    errors(403, 404, 422 => :MessageError)
  end
  def unfavorite
    @post = authorize(Post.find(params[:id]))
    FavoriteManager.remove!(user: CurrentUser.user, post: @post)

    respond_with(@post) do |format|
      format.html { render_favorite_response }
    end
  rescue Favorite::Error => e
    render_expected_error(422, e.message, format: :json)
  end

  private

  # The show page has a single static favorite frame; the index thumbnail grid re-renders the whole
  # thumbnail per post so its score/fav-count/vote-highlighting all stay in sync after favoriting.
  def render_favorite_response
    if turbo_frame_request_id == "post-preview-#{@post.id}"
      render(html: PostsDecorator.new(@post).preview_html(tags: params[:tags], show_cropped: true, stats: true), layout: false)
    else
      render(partial: "posts/partials/show/favorite", locals: { post: @post })
    end
  end

  def tag_query
    params[:tags] || (params[:post] && params[:post][:tags])
  end

  def respond_with_post_after_update(post)
    respond_with(post) do |format|
      format.html do
        if post.warnings.any?
          warnings = post.warnings.full_messages.join(".\n \n")
          if warnings.length > 45_000
            PrivateMessage.create_automated({
              to_id: CurrentUser.user.id,
              title: "Post update notices for post ##{post.id}",
              body:  "While editing post ##{post.id} some notices were generated. Please review them below:\n\n#{warnings[0..45_000]}",
            })
            flash[:notice] = "What the heck did you even do to this poor post? That generated way too many warnings. But most of them were sent to your #{PrivateMessages.plural} anyways"
          elsif warnings.length > 1500
            PrivateMessage.create_automated({
              to_id: CurrentUser.user.id,
              title: "Post update notices for post ##{post.id}",
              body:  "While editing post ##{post.id} some notices were generated. Please review them below:\n\n#{warnings}",
            })
            flash[:notice] = "This edit created a LOT of notices. They have been sent to your #{PrivateMessages.plural}. Please review them"
          else
            flash[:notice] = warnings
          end
        end

        if post.errors.any?
          @message = post.errors.full_messages.join("; ")
          if flash[:notice].present?
            flash[:notice] += "\n\n#{@message}"
          else
            flash[:notice] = @message
          end
        end
        response_params = { q: params[:tags_query], pool_id: params[:pool_id], post_set_id: params[:post_set_id] }
        response_params.compact_blank!
        redirect_to(post_path(post, response_params))
      end

      format.json do
        return render_expected_error(422, post.errors.full_messages.join("; ")) if post.errors.any?
        render(json: post)
      end
    end
  end

  def ensure_can_edit(_post)
    can_edit = CurrentUser.can_post_edit_with_reason
    raise(User::PrivilegeError, "Updater #{User.throttle_reason(can_edit)}") unless can_edit == true
  end

  def ensure_lockdown_disabled
    access_denied if Security::Lockdown.uploads_disabled? && !CurrentUser.user.is_staff?
  end

  def append_pool_to_session(pool)
    recent_pool_ids = session[:recent_pool_ids].to_s.scan(/\d+/)
    recent_pool_ids << pool.id.to_s
    recent_pool_ids = recent_pool_ids.slice(1, 5) if recent_pool_ids.size > 5
    session[:recent_pool_ids] = recent_pool_ids.uniq.join(",")
  end
end
