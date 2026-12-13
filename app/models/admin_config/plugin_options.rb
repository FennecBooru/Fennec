# frozen_string_literal: true

class AdminConfig
  # Options added by plugins. They're used like any other option, but are stored in the plugin_settings column
  # so plugins don't need to change the table.
  #
  # AdminConfig.define_option("enable_stars", type: :boolean, default: true, hint: "Enable starring posts")
  module PluginOptions
    extend(ActiveSupport::Concern)

    # config field types
    TYPES = { boolean: :boolean, integer: :number, text: :text }.freeze

    # has the same methods as a column, for the places that handle both
    Option = Struct.new(:name, :type, :default, :category, :label, :hint) do
      def null
        false
      end

      def cast(value)
        value = ActiveModel::Type.lookup(type).cast(value)
        value.nil? ? default : value
      end
    end

    included do
      class_attribute(:plugin_options, instance_accessor: false, default: {})
    end

    class_methods do
      def define_option(name, type:, default:, category: "Plugins", label: name.titleize, hint: nil)
        raise(ArgumentError, "Unknown option type: #{type}") unless TYPES.key?(type)
        raise(ArgumentError, "Option already defined: #{name}") if plugin_options.key?(name) || method_defined?(name)
        option = Option.new(name, type, default, category, label, hint)
        self.plugin_options = plugin_options.merge(name => option)

        define_method(name) do
          next self.class.env_override(name) if self.class.env_override?(name)
          plugin_settings.fetch(name, default)
        end
        define_method("#{name}?") { !!public_send(name) }
        define_method("#{name}=") { |value| self.plugin_settings = plugin_settings.merge(name => option.cast(value)) }
      end

      # every column and plugin option that holds a setting
      def config_options
        columns.reject { |c| %w[id updated_at plugin_settings].include?(c.name) } + plugin_options.values
      end

      def option?(name)
        plugin_options.key?(name.to_s) || column_names.include?(name.to_s)
      end
    end
  end
end
