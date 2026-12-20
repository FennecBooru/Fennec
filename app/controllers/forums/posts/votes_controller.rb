# frozen_string_literal: true

module Forums
  module Posts
    class VotesController < ApplicationController
      requires_feature(:forums)
      respond_to(:html, except: %i[delete])
      respond_to(:json)
      before_action(:load_forum_post, except: %i[index delete])
      before_action(:validate_forum_post, except: %i[index delete])
      before_action(:validate_no_vote_on_own_post, only: %i[create])
      before_action(:ensure_lockdown_disabled)

      openapi("Search Forum Post Votes", "If you are not Moderator+, you can only see your own votes.", login: true) do
        search(ForumPostVote, limit: false)
        returns([ForumPostVote])
        errors(403)
      end
      def index
        @forum_post_votes = authorize(ForumPostVote).html_includes(request, :user, forum_post: %i[creator])
                                                    .search_current(search_params(ForumPostVote))
                                                    .paginate(params[:page], limit: 100)
        respond_with(@forum_post_votes)
      end

      openapi("Create Forum Post Vote") do
        param(:score, :integer, required: true, enum: [-1, 0, 1])
        returns(ForumPostVote)
        errors(400, 403, 404)
      end
      def create
        authorize(@forum_post, policy_class: ForumPostVotePolicy)
        raise(User::PrivilegeError, "You are not allowed to vote on tag change requests.") if @forum_post.is_aibur? && CurrentUser.user.no_aibur_voting?
        raise(User::PrivilegeError, "You cannot vote on completed tag change requests.") if @forum_post.is_aibur? && !@forum_post.tag_change_request.is_pending?
        @forum_post_vote = VoteManager::ForumPosts.vote!(user: CurrentUser.user, ip_addr: CurrentUser.ip_addr, forum_post: @forum_post, score: params[:score])
        respond_to do |format|
          format.html { render(partial: "forums/posts/votes/frame", locals: { forum_post: @forum_post.reload }, layout: false) }
          format.json { render(json: @forum_post_vote, code: 201) }
        end
      end

      openapi("Delete Forum Post Vote") do
        returns(204)
        errors(400, 403, 404)
      end
      def destroy
        authorize(@forum_post, policy_class: ForumPostVotePolicy)
        raise(User::PrivilegeError, "You cannot unvote on completed tag change requests.") if @forum_post.is_aibur? && !@forum_post.tag_change_request.is_pending?
        VoteManager::ForumPosts.unvote!(forum_post: @forum_post, user: CurrentUser.user)
        respond_to do |format|
          format.html { render(partial: "forums/posts/votes/frame", locals: { forum_post: @forum_post.reload }, layout: false) }
          format.json
        end
      rescue UserVote::Error => e
        render_expected_error(422, e)
      end

      openapi("Delete Forum Post Votes", "You must be Admin+.") do
        param(:ids, :string, "The IDs of the forum post votes, separated by commas.", required: true)
        returns(204)
        errors(403)
      end
      def delete
        authorize(ForumPostVote)
        ids = params[:ids].split(",")

        ids.each do |id|
          VoteManager::ForumPosts.admin_unvote!(id, CurrentUser.user)
        end
      end

      private

      def load_forum_post
        @forum_post = ForumPost.find(params[:forum_post_id])
      end

      def validate_forum_post
        raise(User::PrivilegeError) unless @forum_post.visible?(CurrentUser.user)
        render_expected_error(400, "Forum post does not allow votes.") unless @forum_post.has_voting?
      end

      def validate_no_vote_on_own_post
        raise(User::PrivilegeError, "You cannot vote on your own requests") if @forum_post.creator == CurrentUser.user
      end

      def ensure_lockdown_disabled
        access_denied if Security::Lockdown.votes_disabled? && !CurrentUser.user.is_staff?
      end
    end
  end
end
