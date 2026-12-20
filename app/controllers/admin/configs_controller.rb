# frozen_string_literal: true

module Admin
  class ConfigsController < ApplicationController
    respond_to(:html, :json)
    openapi("Get Admin Config", "You must be Admin+.", login: true, tag: "Admin") do
      returns(:object, "The settings, by name", additionalProperties: {})
      errors(403)
    end
    def show
      @config = authorize(AdminConfig.uncached)
      respond_with(@config)
    end

    openapi("Edit Admin Config", "You must be Admin+. Send the settings to change in `config`.", tag: "Admin") do
      body(key: :config)
      returns(204)
      errors(403, 422)
    end
    def update
      @config = authorize(AdminConfig.uncached)
      input = params[:config].permit!
      attr = policy(@config).permitted_attributes_for_update
      input.select! { |key,| attr.include?(key.to_sym) }
      values = input.to_h do |key, value|
        col = AdminConfig.config_options.find { |c| c.name == key }
        if %i[jsonb object per_level].include?(col&.type)
          next [key, {}] unless value.is_a?(Hash)
          next [key, value.reject { |_k, v| v == "" }.transform_values(&:to_i)]
        end
        next [key, value] if col&.null == true && value == ""
        next [key, value.to_i] if col&.type == :integer
        next [key, value.to_s.truthy?] if col&.type == :boolean
        [key, value]
      end
      @config.update_with!(CurrentUser.user, values)
      notice("Config updated")
      respond_with(@config) do |format|
        format.html { redirect_back_or_to(admin_config_path) }
      end
    end

    openapi("Clear Admin Config Cache", "You must be Admin+.", tag: "Admin") do
      returns(204)
      errors(403)
    end
    def clear_cache
      authorize(AdminConfig).delete_cache
      notice("Config cache cleared")
      respond_to do |format|
        format.html { redirect_back_or_to(admin_config_path) }
        format.json
      end
    end
  end
end
