# frozen_string_literal: true

class StatsController < ApplicationController
  respond_to(:html, :json)

  openapi("Get Stats", tag: "Stats") do
    returns(:object, "The stats, by their name", additionalProperties: { type: %w[integer string] })
  end
  def index
    @stats = StatsUpdater.get.except(*Feature.disabled(:stats))
    respond_with(@stats)
  end
end
