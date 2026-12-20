# frozen_string_literal: true

module Forums
  class PostsController < ApplicationController
    requires_feature(:forums)
    respond_to(:html, :json)
    before_action(:load_post, only: %i[edit show update destroy hide unhide warning mark_spam mark_not_spam])
    before_action(:ensure_lockdown_disabled, except: %i[index show])
    skip_before_action(:api_check)

    openapi("Search Forum Posts") do
      search(ForumPost)
      returns([ForumPost])
    end
    def index
      @query = authorize(ForumPost).search_current(search_params(ForumPost))
      @forum_posts = @query.paginate(params[:page], limit: params[:limit])
      respond_with(@forum_posts) do |format|
        format.html do
          @forum_posts = @forum_posts.includes(:creator, topic: :category).load
        end
      end
    end

    openapi("Get Forum Post", "If the forum post is hidden, you must be the creator or Moderator+ to see it.") do
      returns(ForumPost)
      errors(403, 404)
    end
    def show
      authorize(@forum_post)
      @forum_topic = @forum_post.topic
      if request.format.html? && @forum_post.id == @forum_post.topic.original_post.id
        redirect_to(forum_topic_path(@forum_topic, page: params[:page]))
      else
        respond_with(@forum_post)
      end
    end

    def new
      @forum_post = authorize(ForumPost.new_with_current(:creator, permitted_attributes(ForumPost)))
      respond_with(@forum_post)
    end

    def edit
      authorize(@forum_post)
      respond_with(@forum_post)
    end

    openapi("Create Forum Post") do
      body(ForumPost, required: %i[body topic_id]) do
        field(:do_not_bump_topic, :boolean, "Don't move the topic to the top of the forum.", required: false)
      end
      returns(ForumPost, status: 201)
      errors(403, 422)
    end
    def create
      @forum_post = authorize(ForumPost.new_with_current(:creator, permitted_attributes(ForumPost)))
      with_idempotency_token(ForumPost) { @forum_post.save }
      if @forum_post.errors.none?
        respond_with(@forum_post, location: forum_topic_path(@forum_post.topic, page: @forum_post.forum_topic_page, anchor: "forum_post_#{@forum_post.id}"))
      else
        respond_with(@forum_post)
      end
    end

    openapi("Edit Forum Post", "You must be the creator of the forum post, or Admin+. Marked posts can't be edited.") do
      body(ForumPost)
      returns(204)
      errors(403, 404, 422)
    end
    def update
      authorize(@forum_post)
      @forum_post.update_with_current(:updater, permitted_attributes(@forum_post))
      respond_with(@forum_post, location: forum_topic_path(@forum_post.topic, page: @forum_post.forum_topic_page, anchor: "forum_post_#{@forum_post.id}"))
    end

    openapi("Delete Forum Post", "You must be Admin+.") do
      returns(204)
      errors(403, 404)
    end
    def destroy
      authorize(@forum_post)
      @forum_post.destroy_with_current(:destroyer)
      respond_with(@forum_post)
    end

    openapi("Hide Forum Post", "You must be the creator or Moderator+.") do
      returns(204)
      errors(403, 404)
    end
    def hide
      authorize(@forum_post)
      @forum_post.hide!(CurrentUser.user)
      respond_with(@forum_post)
    end

    openapi("Unhide Forum Post", "You must be Moderator+.") do
      returns(204)
      errors(403, 404)
    end
    def unhide
      authorize(@forum_post)
      @forum_post.unhide!(CurrentUser.user)
      respond_with(@forum_post)
    end

    openapi("Mark Forum Post", "You must be Moderator+.") do
      body { field(:record_type, :string, enum: %w[unmark ban record warning], required: true) }
      returns(spec.ref(:schemas, :DTextResponse))
      errors(403, 404)
    end
    def warning
      authorize(@forum_post)
      if params[:record_type] == "unmark"
        @forum_post.remove_user_warning!(CurrentUser.user)
      else
        @forum_post.user_warned!(params[:record_type], CurrentUser.user)
      end
      respond_with_html_after_update
    end

    openapi("Mark Forum Post As Spam", "You must be Moderator+.") do
      returns(spec.ref(:schemas, :DTextResponse))
      errors(403, 404)
    end
    def mark_spam
      authorize(@forum_post)
      @forum_post.mark_spam!(CurrentUser.user)
      respond_with_html_after_update
    end

    openapi("Mark Forum Post As Not Spam", "You must be Moderator+.") do
      returns(spec.ref(:schemas, :DTextResponse))
      errors(403, 404)
    end
    def mark_not_spam
      authorize(@forum_post)
      @forum_post.mark_not_spam!(CurrentUser.user)
      respond_with_html_after_update
    end

    private

    def respond_with_html_after_update
      @forum_topic = @forum_post.topic
      html = render_to_string(partial: "forums/posts/forum_post", locals: { forum_post: @forum_post, original_forum_post_id: @forum_post.topic.original_post.id }, formats: [:html])
      render(json: { html: html, posts: deferred_posts })
    end

    def load_post
      @forum_post = ForumPost.includes(topic: %i[category]).find(params[:id])
    end

    def ensure_lockdown_disabled
      access_denied if Security::Lockdown.forums_disabled? && !CurrentUser.user.is_staff?
    end
  end
end
