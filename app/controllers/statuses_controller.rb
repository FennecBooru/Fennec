# frozen_string_literal: true

class StatusesController < ApplicationController
  openapi_skip(:show)

  def show
    @results = ServiceStatusChecker.check_all
  end
end
