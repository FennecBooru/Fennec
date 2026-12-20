# frozen_string_literal: true

class CommentsController < ApplicationController
  requires_feature(:comments)
  respond_to(:html, :json)
  before_action(:ensure_lockdown_disabled, except: %i[index search show for_post])
  skip_before_action(:api_check)

  openapi("Search Comments", "Body searches only look at the newest #{Comment::BODY_SEARCH_WINDOW} matches.") do
    search(Comment)
    returns([Comment])
    errors(422)
  end
  def index
    authorize(Comment)
    if params[:group_by] == "comment" || (request.format.json? && params[:group_by] != "post")
      index_by_comment
    else
      index_by_post
    end
  end

  def search
    authorize(Comment)
  end

  openapi("Get Post Comments", "The comments of a post, as HTML.") do
    returns(spec.ref(:schemas, :DTextResponse))
    errors(403, 404)
  end
  def for_post
    @post = authorize(Post.find(params[:id]), policy_class: CommentPolicy)
    @comments = @post.comments
    @comment_votes = CommentVote.for_comments_and_user(@comments.map(&:id), CurrentUser.user.id)
    comment_html = render_to_string(partial: "comments/partials/show/comment", collection: @comments, locals: { post: @post }, formats: [:html])
    respond_with do |format|
      format.json do
        render(json: { html: comment_html, posts: deferred_posts })
      end
    end
  end

  openapi("Get Comment", "If the comment is hidden, you must be the creator or Moderator+ to see it.") do
    returns(Comment)
    errors(403, 404)
  end
  def show
    @comment = authorize(Comment.find(params[:id]))
    @comment_votes = CommentVote.for_comments_and_user([@comment.id], CurrentUser.user.id)
    respond_with(@comment)
  end

  def new
    @comment = authorize(Comment.new_with_current(:creator, permitted_attributes(Comment)))
    respond_with(@comment)
  end

  def edit
    @comment = authorize(Comment.find(params[:id]))
    respond_with(@comment)
  end

  openapi("Create Comment") do
    body(Comment, required: %i[body post_id])
    returns(Comment, status: 201)
    errors(403, 422)
  end
  def create
    @comment = authorize(Comment.new_with_current(:creator, permitted_attributes(Comment)))
    with_idempotency_token(Comment) { @comment.save }
    notice(@comment.valid? ? "Comment posted" : @comment.errors.full_messages.join("; "))
    respond_with(@comment) do |format|
      format.html do
        redirect_back_or_to(@comment.post || comments_path)
      end
    end
  end

  openapi("Edit Comment", "You must be the creator of the comment, or Admin+. Marked comments can't be edited.") do
    body(Comment)
    returns(204)
    errors(403, 404, 422)
  end
  def update
    @comment = authorize(Comment.find(params[:id]))
    @comment.update_with_current(:updater, permitted_attributes(@comment))
    respond_with(@comment, location: post_path(@comment.post_id))
  end

  openapi("Delete Comment", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @comment = authorize(Comment.find(params[:id]))
    @comment.destroy_with_current(:destroyer)
    respond_with(@comment)
  end

  openapi("Hide Comment", "You must be the creator or Moderator+.") do
    returns(204)
    errors(403, 404)
  end
  def hide
    @comment = authorize(Comment.find(params[:id]))
    @comment.hide!(CurrentUser.user)
    respond_with(@comment)
  end

  openapi("Unhide Comment", "You must be Moderator+.") do
    returns(204)
    errors(403, 404)
  end
  def unhide
    @comment = authorize(Comment.find(params[:id]))
    @comment.unhide!(CurrentUser.user)
    respond_with(@comment)
  end

  openapi("Mark Comment", "You must be Moderator+.") do
    body { field(:record_type, :string, enum: %w[unmark ban record warning], required: true) }
    returns(spec.ref(:schemas, :DTextResponse))
    errors(403, 404)
  end
  def warning
    @comment = authorize(Comment.find(params[:id]))
    if params[:record_type] == "unmark"
      @comment.remove_user_warning!(CurrentUser.user)
    else
      @comment.user_warned!(params[:record_type], CurrentUser.user)
    end
    respond_with_html_after_update
  end

  openapi("Mark Comment As Spam", "You must be Moderator+.") do
    returns(spec.ref(:schemas, :DTextResponse))
    errors(403, 404)
  end
  def mark_spam
    @comment = authorize(Comment.find(params[:id]))
    @comment.mark_spam!(CurrentUser.user)
    respond_with_html_after_update
  end

  openapi("Mark Comment As Not Spam", "You must be Moderator+.") do
    returns(spec.ref(:schemas, :DTextResponse))
    errors(403, 404)
  end
  def mark_not_spam
    @comment = authorize(Comment.find(params[:id]))
    @comment.mark_not_spam!(CurrentUser.user)
    respond_with_html_after_update
  end

  private

  def respond_with_html_after_update
    @comment_votes = CommentVote.for_comments_and_user([@comment.id], CurrentUser.user.id)
    html = render_to_string(partial: "comments/partials/show/comment", locals: { comment: @comment, post: nil }, formats: [:html])
    render(json: { html: html, posts: deferred_posts })
  end

  def index_by_post
    tags = params[:tags] || ""
    @posts = Post.tag_match_current("#{tags} order:comment_bumped").paginate(params[:page], limit: 5)
    comment_ids = @posts.flat_map { |post| post.comments.visible(CurrentUser.user).recent.reverse.map(&:id) } if CurrentUser.user.id
    @comment_votes = CommentVote.for_comments_and_user(comment_ids || [], CurrentUser.user.id)
    respond_with(@posts)
  end

  def index_by_comment
    search = search_params(Comment)
    # body searches only cover a fixed number of matches, so don't number pages past them. The page is checked first,
    # since the search runs the full text query
    if Comment.body_search_windowed?(search)
      max_count = Comment::BODY_SEARCH_WINDOW
      Comment.none.paginate(params[:page], limit: params[:limit], max_count: max_count)
    end

    begin
      @comments = Comment.visible(CurrentUser.user)
                         .html_includes(request, :post, :creator, :spam_ticket)
                         .search_current(search)
    rescue ActiveRecord::QueryCanceled
      raise unless max_count
      # expected for very broad body searches, so it's logged here instead of the exception log
      Rails.logger.warn("Comment body search timed out: #{search[:body_matches].inspect}")
      return render_expected_error(422, "Search too broad. Try a more specific search term.")
    end
    @comments = @comments.paginate(params[:page], limit: params[:limit], max_count: max_count)
    respond_with(@comments) do |format|
      format.html do
        @comment_votes = CommentVote.for_comments_and_user(@comments.select { |comment| comment.visible_to?(CurrentUser) }.map(&:id), CurrentUser.user.id)
      end
    end
  end

  def ensure_lockdown_disabled
    access_denied if Security::Lockdown.comments_disabled? && !CurrentUser.user.is_staff?
  end
end
