# frozen_string_literal: true

module Tags
  class RelatedController < ApplicationController
    respond_to(:html, only: %i[show])
    respond_to(:json)

    openapi("List Related Tags", login: true, tag: "Related Tags") do
      param("search[query]", :string, "A tag, or use `*` as a wildcard.", required: true)
      param("search[category_id]", :integer, "Only include tags in this category.")
      returns([:object]) do
        field(:name, :string)
        field(:category_id, :integer)
      end
      errors(403)
    end
    def show
      @related_tags = authorize(RelatedTagQuery.new(query: params[:search][:query], category_id: params[:search][:category_id]))
      throttle!(1)
      expires_in(30.seconds)
      respond_with(@related_tags)
    end

    openapi("List Related Tags Of Multiple Tags", verb: :post, tag: "Related Tags") do
      body do
        field(:query, :string, "Up to 25 tags, separated by spaces.", required: true)
        field(:category_id, :integer, "Only include tags in this category.")
      end
      related = OpenApi::Fields.new(spec) do
        field(:name, :string)
        field(:count, :integer)
        field(:category_id, :integer)
      end
      returns(:object, "The related tags, by the name of the tag", additionalProperties: { type: "array", items: related.to_h })
      errors(403)
    end
    def bulk
      @related_tags = authorize(BulkRelatedTagQuery.new(query: params[:query], category_id: params[:category_id]))
      throttle!(@related_tags.query.size)
      respond_with(@related_tags) do |fmt|
        fmt.json do
          render(json: @related_tags.to_json)
        end
      end
    end

    private

    # counted in tags looked up rather than requests, GETs skip api_check
    def throttle!(amount)
      return if Fennec.config.disable_throttles?
      limit = AdminConfig.get_user(:related_tag_limit, CurrentUser.user)
      return if limit.nil? || limit == Float::INFINITY
      raise(APIThrottled) if RateLimiter.throttle!("related_tags:#{CurrentUser.id}", limit: limit, period: 1.minute, amount: [amount, 1].max)
    end
  end
end
