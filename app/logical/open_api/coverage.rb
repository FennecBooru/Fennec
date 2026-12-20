# frozen_string_literal: true

module OpenApi
  # The routes that can be used with api keys but aren't documented
  module Coverage
    module_function

    # these make it so api keys can't be used
    API_KEY_FILTERS = %i[block_apikey_authentication requires_reauthentication].freeze

    def undocumented
      documented = JSON.parse(Spec.new.to_json)["paths"].flat_map { |path, operations| operations.keys.map { |verb| [verb, path] } }.to_set
      permissions = Permissions.list.to_set
      Spec.routes.filter_map do |name, action, verb, path|
        next if documented.include?([verb, path]) || (verb == "put" && documented.include?(["patch", path]))
        next unless permissions.include?("#{name}:#{action}")
        controller = "#{name.camelize}Controller".safe_constantize
        # routes without an action, and other paths for documented ones
        next unless controller.is_a?(Class) && controller < ApplicationController && controller.action_methods.include?(action)
        next if Documentable.find(controller, action)
        next if Documentable.skipped?(controller, action) || blocks_api_keys?(controller, action)
        "#{name}##{action}"
      end.uniq.sort
    end

    def blocks_api_keys?(controller, action)
      instance = controller.new
      instance.action_name = action.to_s
      controller._process_action_callbacks.any? do |callback|
        next false unless callback.kind == :before && API_KEY_FILTERS.include?(callback.filter)
        applies = ->(condition) { condition.respond_to?(:match?) ? condition.match?(instance) : instance.instance_exec(&condition) }
        callback.instance_variable_get(:@if).all?(&applies) && callback.instance_variable_get(:@unless).none?(&applies)
      end
    end
  end
end
