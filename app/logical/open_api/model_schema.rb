# frozen_string_literal: true

module OpenApi
  # What the api returns for a model, from the api_attributes of its policy.
  # Anything in there that isn't a column needs to be in an openapi_schema block in the model.
  # Fields with required: false in the block are for ones that depend on the record, and are always listed as they're written.
  class ModelSchema
    def initialize(spec, klass)
      @spec = spec
      @klass = klass
    end

    def to_h
      documented = documented_fields
      options = @klass.openapi_schema_options
      if options[:replace]
        Array(options[:except]&.call).each { |name| documented.remove(name) }
        return documented.to_h
      end
      optional = documented.properties.except(*documented.required)
      fields = Fields.new(@spec)
      Levels.lowest(@klass.new, &:api_attributes).each do |attribute, level|
        name = ApiMethods.api_name(attribute).to_sym
        next if optional.key?(name)
        schema = documented.properties[name] || column_schema(attribute) || user_name_schema(attribute) || guessed_schema(attribute)
        raise(UnknownType, "#{@klass.name}##{attribute} isn't a column, add it to openapi_schema") if schema.nil?
        fields.add(name, Levels.describe(schema, level), required: level == User::Levels::ANONYMOUS)
      end
      optional.each { |name, schema| fields.add(name, schema, required: false) }
      fields.to_h
    end

    # what the blocks of the model have for a field, for bodies
    def documented(name)
      @documented ||= documented_fields
      @documented.properties[name.to_sym]
    end

    private

    def documented_fields
      fields = Fields.new(@spec)
      @klass.ancestors.reverse_each do |owner|
        next unless owner.respond_to?(:openapi_schemas)
        owner.openapi_schemas.each { |block| fields.instance_exec(&block) }
      end
      fields
    end

    def column_schema(attribute)
      type, options = Types.column(@klass, attribute)
      Types.schema(@spec, type, **options) if type
    end

    def guessed_schema(attribute)
      return Types.schema(@spec, :boolean) if attribute.to_s.end_with?("?")
      Types.schema(@spec, :integer) if attribute.to_s.end_with?("_count")
    end

    # creator_name for a creator, from belongs_to_user
    def user_name_schema(attribute)
      reflection = @klass.reflect_on_association(attribute.to_s.delete_suffix("_name")) if attribute.to_s.end_with?("_name")
      return if reflection.nil? || reflection.polymorphic? || reflection.klass != User
      Types.schema(@spec, :string, nullable: @klass.columns_hash[reflection.foreign_key.to_s]&.null)
    end
  end
end
