# frozen_string_literal: true

module OpenApi
  # The search[...] params of a model. The types are from its query_dsl, and only what its policy permits is included.
  class Search
    TEXT = "Finds matching words, or use `*` as a wildcard."
    WILDCARD = "`*` can be used as a wildcard."
    MULTI = "Separate multiple with commas."
    IP = "An IP address or range."

    def initialize(spec, klass, action: nil, documented: nil)
      @spec = spec
      @klass = klass
      @method = :"permitted_search_params_for_#{action}"
      @documented = documented || Fields.new(spec, required: false)
    end

    # name => schema, the ones in the block are always included, for searches the policy doesn't list
    def to_h
      result = permitted.to_h do |(name, nested), level|
        schema = nested ? nested_schema(name) : schema_for(name)
        raise(UnknownType, "search[#{name}] of #{@klass.name} isn't in its query_dsl, add it to the block of search") if schema.nil?
        [name, Levels.describe(schema, level)]
      end
      @documented.properties.merge(result)
    end

    # the ones that aren't from an association, for when this is the association
    def to_schema
      properties = permitted.reject { |(_name, nested), _level| nested }.filter_map do |(name, _nested), level|
        schema = schema_for(name)
        [name, Levels.describe(schema, level)] if schema
      end
      { type: "object", properties: properties.to_h }
    end

    private

    # [name, nested] => level
    def permitted
      # these are permitted for every model, but not all of them have the columns
      missing = %i[created_at updated_at].reject { |name| @klass.column_names.include?(name.to_s) }
      Levels.lowest(@klass) do |policy|
        params = policy.respond_to?(@method) ? policy.public_send(@method) : policy.permitted_search_params
        params -= missing
        params.flat_map { |param| param.is_a?(Hash) ? param.map { |name, value| [name, value.present?] } : [[param, false]] }
      end
    end

    def dsl
      @dsl ||= @klass.query_dsl.build
    end

    def schema_for(name)
      return @documented.properties[name] if @documented.properties.key?(name)
      return order if name == :order
      _, column, type, _, options = dsl[:fields].find { |field| field.first == name }
      field_schema(name, column, type, options || {}) if type
    end

    def nested_schema(name)
      return @documented.properties[name] if @documented.properties.key?(name)
      _, klass = dsl[:associations].find { |association| association.first == name }
      @spec.search(klass) if klass
    end

    def order
      orders = @klass.available_orders
      Types.schema(@spec, :string, enum: orders.map(&:to_s).presence)
    end

    def field_schema(name, column, type, options)
      multi = MULTI if options[:multi]
      case type
      when :integer  then @spec.ref(:schemas, :NumericSearch)
      when :datetime then @spec.ref(:schemas, :DateSearch)
      when :boolean, :present then Types.schema(@spec, :boolean)
      when :inet     then Types.schema(@spec, :string, description: IP)
      when Proc      then custom_schema(name, options[:type], multi)
      else
        enum = column_enum(column) unless options[:multi]
        hint = options[:like] || options[:ilike] ? WILDCARD : TEXT
        Types.schema(@spec, :string, enum: enum, description: [(hint unless enum), multi].compact.join(" ").presence)
      end
    end

    # unlike fields, these only take a single number unless they're multi
    def custom_schema(name, type, multi)
      type ||= name.to_s.start_with?("is_", "has_") ? :boolean : :string
      return field_schema(name, nil, type, {}) if %i[datetime inet].include?(type)
      type = %i[integer string] if type == :integer && multi
      Types.schema(@spec, type, description: multi)
    end

    def column_enum(column)
      table, column = column.to_s.split(".") if column.to_s.include?(".")
      Types.column(@klass, column)&.last&.dig(:enum) if table.nil? || table == @klass.table_name
    end
  end
end
