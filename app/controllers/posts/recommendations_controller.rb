# frozen_string_literal: true

module Posts
  class RecommendationsController < ApplicationController
    respond_to(:json, :html)
    before_action(:validate_enabled)

    openapi("Get Post Recommendations", "Either for a post or for a user, which are based on their favorites.", path: "/posts/recommendations") do
      param(:limit, :integer, minimum: 1, maximum: 50, default: 50)
      param("search[post_id]", :integer)
      param("search[user_id]", :integer)
      param("search[user_name]", :string)
      param("search[post_tags_match]", :string)
      param("search[max_recommendations]", :integer, "How many to look through, before they're filtered.")
      returns([:object]) do
        field(:score, :number)
        field(:post, spec.ref(:schemas, :Post))
      end
      errors(403, 404)
    end
    def show
      authorize(:recommender)
      limit = params.fetch(:limit, 50).to_i.clamp(1, 50)
      sp = search_params
      sp[:post_id] = params[:post_id] if params[:post_id].present?
      sp[:user_id] = params[:user_id] if params[:user_id].present?
      # they're based on the user's favorites
      feature_unavailable! if !Feature.enabled?(:favorites) && (sp[:user_id].present? || sp[:user_name].present?)
      @recs = Recommender.search(sp, CurrentUser.user).take(limit)
      @posts = @recs.pluck(:post)

      respond_with(@recs)
    end

    private

    def validate_enabled
      raise(FeatureUnavailable) unless Recommender.enabled?
    end
  end
end
