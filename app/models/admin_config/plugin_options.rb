# frozen_string_literal: true

class AdminConfig
  # Options added by plugins. They're used like any other option, but are stored in the plugin_settings column
  # so plugins don't need to change the table.
  #
  # AdminConfig.define_option("enable_stars", type: :boolean, default: true, hint: "Enable starring posts")
  module PluginOptions
    extend(ActiveSupport::Concern)

    # config field types
    TYPES = { boolean: :boolean, integer: :number, text: :text, object: :object, per_level: :per_level }.freeze

    # has the same methods as a column, for the places that handle both
    Option = Struct.new(:name, :type, :default, :category, :label, :hint, :bypass_for, :on_change, :plugin, :minimum, :after, :before) do
      # the label and hint can be lambdas, for ones that can change
      def text(attribute)
        value = public_send(attribute)
        value.respond_to?(:call) ? value.call : value
      end

      def null
        false
      end

      def cast(value)
        # a hash of numbers, like { "min" => 1, "max" => 5 }, or by user level for per_level
        return value.is_a?(Hash) ? value.to_h : default if %i[object per_level].include?(type)
        # ActiveModel has no text type, it's a string there
        value = ActiveModel::Type.lookup(type == :text ? :string : type).cast(value)
        value.nil? ? default : value
      end
    end

    included do
      class_attribute(:plugin_options, instance_accessor: false, default: {})
    end

    class_methods do
      # bypass: adds an option for the level that can ignore this one, see AdminConfig.bypass?
      # minimum: the lowest level shown for the per_level type
      # on_change: called with the new value in a job after it changes
      # after:, before: the names of other options in the category to put it next to, see Positioning
      def define_option(name, type:, default:, category: "Plugins", label: name.titleize, hint: nil, bypass: nil, bypass_for: nil, on_change: nil, minimum: User::Levels::MEMBER, after: nil, before: nil)
        raise(ArgumentError, "Unknown option type: #{type}") unless TYPES.key?(type)
        raise(ArgumentError, "Option already defined: #{name}") if plugin_options.key?(name) || method_defined?(name)
        option = Option.new(name, type, default, category, label, hint, bypass_for, on_change, Fennec::Plugin.current, minimum, after, before)
        self.plugin_options = plugin_options.merge(name => option)

        define_method(name) do
          next self.class.env_override(name) if self.class.env_override?(name)
          plugin_settings.fetch(name, default)
        end
        define_method("#{name}?") { !!public_send(name) }
        define_method("#{name}=") { |value| self.plugin_settings = plugin_settings.merge(name => option.cast(value)) }
        define_option("#{name}_bypass", type: :integer, default: bypass, bypass_for: name) if bypass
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
