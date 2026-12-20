# frozen_string_literal: true

module OpenApi
  # Types can be:
  #   :string            one of the names below
  #   [:string]          an array of them
  #   %i[integer string] either of them
  #   Pool               what the api returns for a model
  module Types
    module_function

    NAMES = {
      any:      {},
      array:    { type: "array" },
      boolean:  { type: "boolean" },
      date:     { type: "string", format: "date" },
      file:     { type: "string", format: "binary" },
      datetime: { type: "string", format: "date-time" },
      integer:  { type: "integer" },
      null:     { type: "null" },
      number:   { type: "number" },
      object:   { type: "object" },
      string:   { type: "string" },
      uuid:     { type: "string", format: "uuid" },
    }.freeze
    COLUMNS = {
      decimal: :string, # so they don't lose precision
      float:   :number,
      inet:    :string,
      json:    :any,
      jsonb:   :any,
      text:    :string,
    }.freeze

    def schema(spec, type, nullable: false, **options)
      result = convert(spec, type).merge(options.compact)
      nullable ? nullable(result) : result
    end

    def convert(spec, type)
      case type
      when Symbol then NAMES.fetch(type) { raise(ArgumentError, "Unknown type: #{type}") }.dup
      when Hash   then type
      when Class  then spec.model(type)
      when Array
        return { type: "array", items: convert(spec, type.first) } if type.one?
        { anyOf: type.map { |t| convert(spec, t) } }
      else raise(ArgumentError, "Unknown type: #{type.inspect}")
      end
    end

    def nullable(schema)
      return schema if schema.empty?
      return { anyOf: [schema, NAMES[:null]] } unless schema[:type].is_a?(String)
      schema = schema.merge(enum: [*schema[:enum], nil]) if schema[:enum]
      schema.merge(type: [schema[:type], "null"])
    end

    # the type and options of a column
    def column(klass, name)
      column = klass.columns_hash[name.to_s]
      return if column.nil?
      type = COLUMNS.fetch(column.type, column.type)
      enum = klass.defined_enums[name.to_s]&.keys
      type = :string if enum
      type = [type] if column.array?
      [type, { nullable: column.null, enum: enum || inclusion(klass, name) }.compact]
    end

    # the values allowed by a validation, unless they can change
    def inclusion(klass, name)
      validator = klass.validators_on(name).find { |v| v.kind == :inclusion && !v.options.keys.intersect?(%i[if unless on]) }
      return if validator.nil?
      values = validator.options[:in] || validator.options[:within]
      values if values.is_a?(Array) && values.all? { |value| value.is_a?(String) || value.is_a?(Integer) }
    end
  end
end
