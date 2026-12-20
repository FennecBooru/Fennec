# frozen_string_literal: true

module Forums
  class TopicsController < ApplicationController
    requires_feature(:forums)
    respond_to(:html, :json)
    before_action(:load_topic, except: %i[index new create])
    before_action(:ensure_lockdown_disabled, except: %i[index show])
    skip_before_action(:api_check)

    openapi("Search Forum Topics") do
      search(ForumTopic)
      returns([ForumTopic])
    end
    def index
      params[:search] ||= {}
      params[:search][:order] ||= "sticky" if request.format.html?

      @query = authorize(ForumTopic).html_includes(request, :creator, :updater, :category, :statuses, posts: :creator, last_post: :creator)
                                    .search_current(search_params(ForumTopic))
      @forum_topics = @query.paginate(params[:page], limit: params[:limit] || 50)

      respond_with(@forum_topics) do |format|
        format.html do
          # TODO: revisit muting, it may need to be further optimized or removed due to performance issues

          @category = ForumCategory.find_by(id: params.dig(:search, :category_id)) if params.dig(:search, :category_id).present?
        end
      end
    end

    openapi("Get Forum Topic", "If the forum topic is hidden, you must be the creator or Moderator+ to see it.") do
      returns(ForumTopic)
      errors(403, 404)
    end
    def show
      authorize(@forum_topic)
      if request.format.html?
        @forum_topic.mark_as_read!(CurrentUser.user)
      end
      @forum_posts = ForumPost.html_includes(request, :creator, :spam_ticket, :last_edit_version, topic: %i[category original_post], votes: %i[user])
                              .permitted(CurrentUser.user)
                              .search_current({ topic_id: @forum_topic.id, visible: false })
                              .reorder("forum_posts.id")
                              .paginate(params[:page])
      respond_with(@forum_topic)
    end

    def new
      @forum_topic = authorize(ForumTopic.new_with_current(:creator, permitted_attributes(ForumTopic)))
      @forum_topic.original_post = ForumPost.new_with_current(:creator, permitted_attributes(ForumTopic)[:original_post_attributes])
      respond_with(@forum_topic)
    end

    def edit
      authorize(@forum_topic)
      respond_with(@forum_topic)
    end

    openapi("Create Forum Topic") do
      body(ForumTopic, required: %i[title category_id original_post_attributes]) do
        field(:original_post_attributes, :object) do
          field(:body, :string)
          field(:allow_voting, :boolean, required: false)
        end
      end
      returns(ForumTopic, status: 201)
      errors(403, 422)
    end
    def create
      @forum_topic = authorize(ForumTopic.new_with_current(:creator, permitted_attributes(ForumTopic)))
      with_idempotency_token(ForumTopic) { @forum_topic.save }
      respond_with(@forum_topic)
    end

    openapi("Edit Forum Topic", "You must be the creator of the forum topic, or Admin+.") do
      body(ForumTopic) do
        field(:original_post_attributes, :object) do
          field(:id, :integer, "The ID of the first post.")
          field(:body, :string, required: false)
          field(:allow_voting, :boolean, required: false)
        end
        field(:do_not_bump, :boolean, "Don't move the topic to the top of the forum when changing the title.", required: false)
      end
      returns(204)
      errors(403, 404, 422)
    end
    def update
      authorize(@forum_topic)
      @forum_topic.update_with_current(:updater, permitted_attributes(@forum_topic))
      respond_with(@forum_topic)
    end

    openapi("Delete Forum Topic", "You must be Admin+.") do
      returns(204)
      errors(403, 404)
    end
    def destroy
      authorize(@forum_topic)
      @forum_topic.destroy_with_current(:destroyer)
      notice("Topic deleted")
      respond_with(@forum_topic, location: forum_topics_path)
    end

    openapi("Hide Forum Topic", "You must be the creator or Moderator+.") do
      returns(204)
      errors(403, 404, 422)
    end
    def hide
      authorize(@forum_topic)
      @forum_topic.hide!(CurrentUser.user)
      if @forum_topic.errors.any?
        respond_with(@forum_topic) do |format|
          format.html do
            redirect_back_or_to(forum_topic_path(@forum_topic), notice: "Failed to hide topic: #{@forum_topic.errors.full_messages.join('; ')}")
          end
        end
      else
        notice("Topic hidden")
        respond_with(@forum_topic)
      end
    end

    openapi("Unhide Forum Topic", "You must be Moderator+.") do
      returns(204)
      errors(403, 404)
    end
    def unhide
      authorize(@forum_topic)
      @forum_topic.unhide!(CurrentUser.user)
      notice("Topic unhidden")
      respond_with(@forum_topic)
    end

    openapi("Lock Forum Topic", "You must be Moderator+.") do
      param(:lock_reason, :string)
      returns(204)
      errors(403, 404, 422)
    end
    def lock
      authorize(@forum_topic)
      @forum_topic.update_with_current(:updater, is_locked: true, lock_reason: params[:lock_reason])
      notice("Topic locked")
      respond_with(@forum_topic)
    end

    openapi("Unlock Forum Topic", "You must be Moderator+.") do
      returns(204)
      errors(403, 404)
    end
    def unlock
      authorize(@forum_topic)
      @forum_topic.update_with_current(:updater, is_locked: false, lock_reason: nil)
      notice("Topic unlocked")
      respond_with(@forum_topic)
    end

    openapi("Sticky Forum Topic", "You must be Moderator+.") do
      returns(204)
      errors(403, 404)
    end
    def sticky
      authorize(@forum_topic)
      @forum_topic.update_with_current(:updater, is_sticky: true)
      notice("Topic stickied")
      respond_with(@forum_topic)
    end

    openapi("Unsticky Forum Topic", "You must be Moderator+.") do
      returns(204)
      errors(403, 404)
    end
    def unsticky
      authorize(@forum_topic)
      @forum_topic.update_with_current(:updater, is_sticky: false)
      notice("Topic unstickied")
      respond_with(@forum_topic)
    end

    openapi("Mark Forum Topic As Read") do
      returns(204)
      errors(403, 404)
    end
    def mark_as_read
      authorize(@forum_topic)
      @forum_topic.mark_as_read!(CurrentUser.user)
      respond_to do |format|
        format.html { redirect_back_or_to(forum_topic_path(@forum_topic)) }
        format.json
      end
    end

    openapi("Subscribe To Forum Topic") do
      returns(204)
      errors(403, 404)
    end
    def subscribe
      authorize(@forum_topic)
      status = ForumTopicStatus.find_by(forum_topic_id: @forum_topic, user_id: CurrentUser.user.id)
      if status
        status.update(subscription: true, subscription_last_read_at: @forum_topic.updated_at, mute: false)
      else
        ForumTopicStatus.create(forum_topic_id: @forum_topic.id, user_id: CurrentUser.user.id, subscription_last_read_at: @forum_topic.updated_at, subscription: true)
      end
      respond_with(@forum_topic)
    end

    openapi("Unsubscribe From Forum Topic") do
      returns(204)
      errors(403, 404)
    end
    def unsubscribe
      authorize(@forum_topic)
      status = ForumTopicStatus.find_by(forum_topic_id: @forum_topic.id, user_id: CurrentUser.user.id, subscription: true)
      status&.destroy
      respond_with(@forum_topic)
    end

    openapi("Mute Forum Topic") do
      returns(204)
      errors(403, 404)
    end
    def mute
      authorize(@forum_topic)
      status = ForumTopicStatus.find_by(forum_topic_id: @forum_topic.id, user_id: CurrentUser.user.id)
      if status
        status.update(mute: true, subscription: false, subscription_last_read_at: nil)
      else
        ForumTopicStatus.create(forum_topic_id: @forum_topic.id, user_id: CurrentUser.user.id, mute: true)
      end
      respond_with(@forum_topic)
    end

    openapi("Unmute Forum Topic") do
      returns(204)
      errors(403, 404)
    end
    def unmute
      authorize(@forum_topic)
      status = ForumTopicStatus.find_by(forum_topic_id: @forum_topic.id, user_id: CurrentUser.user.id, mute: true)
      status&.destroy
      respond_with(@forum_topic)
    end

    private

    def load_topic
      @forum_topic = ForumTopic.includes(:category).find(params[:id])
    end

    def ensure_lockdown_disabled
      access_denied if Security::Lockdown.forums_disabled? && !CurrentUser.user.is_staff?
    end
  end
end
