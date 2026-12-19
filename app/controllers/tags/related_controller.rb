# frozen_string_literal: true

module Tags
  class RelatedController < ApplicationController
    respond_to(:html, only: %i[show])
    respond_to(:json)

    def show
      @related_tags = authorize(RelatedTagQuery.new(query: params[:search][:query], category_id: params[:search][:category_id]))
      throttle!(1)
      expires_in(30.seconds)
      respond_with(@related_tags)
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
