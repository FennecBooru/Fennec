# frozen_string_literal: true

module OpenApi
  # The properties of an object
  class Fields
    attr_reader(:spec, :properties, :required)

    def initialize(spec, required: true, &block)
      @spec = spec
      @default_required = required
      @properties = {}
      @required = []
      instance_exec(&block) if block
    end

    # field(:post_count, :integer, "How many posts there are")
    # field(:details, :object) { field(:name, :string) }, or [:object] for an array of them
    def field(name, type, description = nil, required: @default_required, **, &block)
      if block
        object = Fields.new(spec, &block).to_h
        type = type.is_a?(Array) ? [object] : object
      end
      add(name, Types.schema(spec, type, description: description, **), required: required)
    end

    # the values of logs, which depend on their action. formatters is action => { json: [names] }
    def log_values(formatters)
      field(:action, :string, enum: formatters.keys.map(&:to_s).sort)
      actions = formatters.each_with_object({}) do |(action, formatter), result|
        Array(formatter[:json]).each { |name| (result[name] ||= []) << action if name.is_a?(Symbol) }
      end
      actions.sort.each do |name, list|
        field(name, name.end_with?("_id") ? :integer : :any, "Only for #{list.sort.map { |action| "`#{action}`" }.join(', ')}.", required: false)
      end
    end

    # the type of a column, for when it isn't found from the api attributes
    def column(klass, name, description = nil, **)
      type, options = Types.column(klass, name)
      raise(UnknownType, "#{klass.name}##{name} isn't a column") if type.nil?
      field(name, type, description, **options, **)
    end

    def remove(name)
      properties.delete(name.to_sym)
      required.delete(name.to_sym)
    end

    def add(name, schema, required: @default_required)
      name = name.to_sym
      properties[name] = schema
      @required.delete(name)
      @required << name if required
    end

    def to_h
      { type: "object", required: required.map(&:to_s).presence, properties: properties }.compact
    end
  end
end
