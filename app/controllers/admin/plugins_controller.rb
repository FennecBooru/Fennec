# frozen_string_literal: true

module Admin
  class PluginsController < ApplicationController
    def index
      authorize(:plugin)
      @plugins = (Fennec::Plugin.installed + Fennec::Plugin.unloaded).sort_by(&:title)
    end
  end
end
