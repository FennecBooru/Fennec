# frozen_string_literal: true

module Users
  class BlacklistsController < ApplicationController
    MAX_POST_IDS = 1000
    # escaped, it has to fit in a cookie alongside the others
    ANONYMOUS_MAX_BYTES = 3000

    openapi("Get Blacklist", "Your blacklist's filters, and which of them the given posts match.") do
      param(:post_ids, :string, "Comma separated post ids to match against.")
      returns(spec.ref(:schemas, :BlacklistResponse))
    end
    def show
      render(json: blacklist_json(PostBlacklist.current(CurrentUser.user)))
    end

    openapi("Update Blacklist", "Anonymous blacklists are kept in a cookie instead.") do
      body do
        field(:blacklisted_tags, :string, required: true)
        field(:post_ids, :string, "Comma separated post ids to match against.")
      end
      returns(spec.ref(:schemas, :BlacklistResponse))
      errors(403, 422)
    end
    def update
      text = params[:blacklisted_tags].to_s
      user = CurrentUser.user

      if user.is_anonymous?
        return render_expected_error(422, "Blacklist is too long, log in to save a longer one") if CGI.escape(text).bytesize > ANONYMOUS_MAX_BYTES
        cookies[PostBlacklist::ANONYMOUS_COOKIE] = { value: text, expires: 1.year.from_now, same_site: :lax }
      else
        user = User.find(user.id)
        raise(User::PrivilegeError, "Must verify account email") unless user.is_verified?
        return render_expected_error(422, user.errors.full_messages.join("; ")) unless user.update(blacklisted_tags: text)
        text = user.blacklisted_tags
      end

      render(json: blacklist_json(PostBlacklist.new(text, user, disabled: cookies[PostBlacklist::DISABLED_COOKIE])))
    end

    private

    def blacklist_json(blacklist)
      {
        blacklisted_tags: blacklist.text,
        filters:          blacklist.filters,
        matches:          posts.to_h { |post| [post.id, blacklist.matches(post)] },
      }
    end

    def posts
      ids = params[:post_ids].to_s.split(",").map(&:to_i).select(&:positive?).uniq.first(MAX_POST_IDS)
      return [] if ids.empty?
      user = CurrentUser.user
      Post.includes(:uploader).where(id: ids).reject { |post| post.loginblocked?(user) || post.safeblocked?(user) }
    end
  end
end
