# frozen_string_literal: true

class StatsController < ApplicationController
  respond_to(:html, :json)

  def index
    @stats = StatsUpdater.get.except(*Feature.disabled(:stats))
    respond_with(@stats)
  end
end
