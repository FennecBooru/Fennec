# frozen_string_literal: true

module OpenApi
  # An action, the methods here can be used in the block passed to openapi
  class Operation
    ERRORS = { 400 => :MessageError, 403 => :AccessDenied, 404 => :NotFound, 410 => :MessageError, 413 => :MessageError, 422 => :ExpectedError, 429 => :MessageError, 503 => :MessageError }.freeze

    attr_reader(:spec, :controller, :action, :verb)

    def initialize(spec, controller:, action:, verb:, path_params:, definition:)
      @spec = spec
      @controller = controller
      @action = action
      @verb = verb
      @definition = definition
      @parameters = {}
      @responses = {}
      path_params.each { |name| path(name, name.to_s.end_with?("id") ? :integer : :string) }
      instance_exec(&definition.block) if definition.block
    end

    # the search params of a model, limit: false is for when how many there are on a page can't be changed. fields in the block are for ones its query_dsl doesn't have the type of
    def search(klass, limit: true, &)
      paginated(limit: limit)
      Search.new(spec, klass, action: action, documented: Fields.new(spec, required: false, &)).to_h.each do |name, schema|
        nested = schema[:$ref]&.end_with?("SearchParams")
        add_parameter("search[#{name}]", :query, schema, **({ style: "deepObject", explode: true } if nested))
      end
    end

    # only needed without search
    def paginated(limit: true)
      [(:limit if limit), :page].compact.each { |name| @parameters[name] = spec.ref(:parameters, name) }
    end

    def param(name, type, description = nil, required: false, **)
      add_parameter(name, :query, Types.schema(spec, type, **), description: description, required: required)
    end

    # only needed to change the type or description
    def path(name, type, description = nil, **)
      add_parameter(name, :path, Types.schema(spec, type, **), description: description, required: true)
    end

    # what the policy of a model permits, fields in the block are for ones that aren't columns. without a model it's only the fields
    # action: is for when the policy has the attributes under another name
    # multipart: is for uploading files
    # body([:object]) is an array of objects with the fields
    def body(klass = nil, required: [], action: self.action, multipart: false, key: (klass.model_name.param_key if klass.is_a?(Class)), &)
      return @body = { required: true, content: json(type: "array", items: Fields.new(spec, &).to_h) } if klass == [:object]
      fields = Fields.new(spec, required: false, &)
      fields = permitted_fields(klass, fields, required, action) if klass
      schema = fields.to_h
      return @body = { required: true, content: { "multipart/form-data" => { schema: multipart_schema(schema, key) } } } if multipart
      schema = { type: "object", required: [key.to_s], properties: { key => schema } } if key
      @body = { required: true, content: json(schema) }
    end

    # returns(204), returns(Pool), returns([Pool]), or returns(Pool, status: 201)
    # fields in the block are added to the ones of the model, or are all there is with :object
    def returns(type, description = "Success", status: 200, **, &block)
      return @responses[type] = { description: description } if type.is_a?(Integer)
      type = with_fields(type, Fields.new(spec, &block).to_h) if block
      @responses[status] = { description: description, content: json(Types.schema(spec, type, **)) }
    end

    # errors(403, 404), or errors(422 => :MessageError) if it isn't the usual response for that status
    def errors(*statuses, **responses)
      statuses.index_with { |status| ERRORS.fetch(status) }.merge(responses).each do |status, response|
        @responses[status] = spec.ref(:responses, response)
      end
    end

    def to_h
      raise(ArgumentError, "#{controller.name}##{action} doesn't have a response") if @responses.empty?
      {
        summary:     @definition.summary,
        description: @definition.description,
        tags:        [tag],
        security:    ([{ basicAuth: [] }] if @definition.options.fetch(:login, verb != "get")),
        parameters:  @parameters.values.presence,
        requestBody: @body,
        responses:   @responses.sort.to_h,
      }.compact
    end

    private

    # pools/versions => Pool Versions
    def tag
      @definition.options.fetch(:tag) do
        *parents, name = controller.controller_path.split("/")
        [*parents.map(&:singularize), name].join(" ").titleize
      end
    end

    def add_parameter(name, location, schema, description: nil, required: nil, **)
      @parameters[name.to_sym] = { name: name.to_s, in: location.to_s, description: description, required: required.presence, schema: schema, ** }.compact
    end

    def with_fields(type, fields)
      return [with_fields(type.first, fields)] if type.is_a?(Array)
      type == :object ? fields : { allOf: [Types.schema(spec, type), fields] }
    end

    # these don't have objects, so the keys are like mascot[file] and upload[upload_media_asset_attributes][checksum]
    def multipart_schema(schema, key)
      required = []
      properties = {}
      schema[:properties].each do |field, value|
        name = "#{key}[#{field}]"
        if value[:type] == "object" && value[:properties]
          nested = multipart_schema(value, name)
          properties.merge!(nested[:properties])
          required.concat(nested[:required]) if nested[:required] && schema[:required]&.include?(field.to_s)
        else
          properties[name] = value
          required << name if schema[:required]&.include?(field.to_s)
        end
      end
      { type: "object", required: required.presence, properties: properties }.compact
    end

    def json(schema)
      { "application/json" => { schema: schema } }
    end

    def permitted_fields(klass, documented, required, action)
      method = :"permitted_attributes_for_#{action}"
      permitted = permitted_by_level(klass, method)
      lowest = permitted.values.min
      permitted.each_with_object(Fields.new(spec, required: false)) do |((name, nested), level), fields|
        schema = documented.properties[name] || column_schema(klass, name, nested) || ModelSchema.new(spec, klass).documented(name)&.except(:description)
        raise(UnknownType, "#{name} isn't a column of #{klass.name}, add it to the block of body") if schema.nil?
        fields.add(name, Levels.describe(schema, level, from: lowest), required: required.include?(name))
      end
    end

    # some policies need a record for their attributes
    def permitted_by_level(klass, method)
      lowest_permitted(klass, method)
    rescue NoMethodError
      lowest_permitted(klass.new, method)
    end

    def lowest_permitted(record, method)
      Levels.lowest(record) do |policy|
        attributes = policy.respond_to?(method) ? policy.public_send(method) : policy.permitted_attributes
        attributes.flat_map { |attribute| attribute.is_a?(Hash) ? attribute.keys.map { |name| [name, true] } : [[attribute, false]] }
      end
    end

    def column_schema(klass, name, nested)
      type, options = Types.column(klass, name)
      # rails only accepts an array if it's permitted as one, array_attribute splits strings
      return Types.schema(spec, :string, description: "Separate multiple with spaces.") if type.is_a?(Array) && !nested
      Types.schema(spec, type, **options) if type
    end
  end
end
