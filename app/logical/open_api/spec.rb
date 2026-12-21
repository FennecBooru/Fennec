# frozen_string_literal: true

module OpenApi
  # Builds the document from the actions with openapi blocks, including the ones of plugins that are loaded.
  class Spec
    def initialize
      @schemas = {}
    end

    def ref(type, name)
      { "$ref": "#/components/#{type}/#{name}" }
    end

    def model(klass)
      component(klass.name.delete(":")) { ModelSchema.new(self, klass).to_h }
    end

    # the search params of a model that's an association of the one being searched
    def search(klass)
      component("#{klass.name.delete(':')}SearchParams") { Search.new(self, klass).to_schema }
    end

    # [controller, action, verb, path, path params]
    def self.routes
      Rails.application.routes.routes.reject(&:internal).filter_map do |route|
        next if route.defaults[:controller].blank? || route.defaults[:action].blank? || route.verb.blank?
        path = route.path.spec.to_s.delete_suffix("(.:format)").gsub(/[:*](\w+)/, '{\1}')
        route.verb.split("|").map { |verb| [route.defaults[:controller], route.defaults[:action], verb.downcase, "#{path}.json", route.required_parts] }
      end.flatten(1)
    end

    def paths
      routes = self.class.routes
      patches = routes.select { |route| route.third == "patch" }.to_set { |name, action, _verb, path| [name, action, path] }
      routes.each_with_object({}) do |(name, action, verb, path, path_params), result|
        # update has both
        next if verb == "put" && patches.include?([name, action, path])
        controller = "#{name.camelize}Controller".safe_constantize
        definition = Documentable.find(controller, action) if controller.respond_to?(:openapi_definitions)
        next if definition.nil? || verb != definition.options.fetch(:verb, verb).to_s || path != "#{definition.options.fetch(:path, path.delete_suffix('.json'))}.json"
        result[path] ||= {}
        result[path][verb] ||= Operation.new(self, controller: controller, action: action, verb: verb, path_params: path_params, definition: definition).to_h
      end
    end

    def to_h
      # some models return different things for the current user, and it's the same for everyone
      paths = CurrentUser.scoped(User.anonymous) { self.paths } # rubocop:disable YiffSpace/CurrentOutsideOfRequests
      {
        openapi:    "3.1.0",
        info:       info,
        servers:    [{ url: Fennec.config.hostname }],
        paths:      paths,
        components: {
          securitySchemes: { basicAuth: { type: "http", scheme: "basic", description: "Your name and an API key." } },
          parameters:      parameters,
          responses:       responses,
          schemas:         value_schemas.merge(@schemas),
        },
      }.deep_stringify_keys
    end

    def to_json(*)
      to_h.to_json(*)
    end

    private

    def info
      terms = StaticPage.find("terms_of_service")
      {
        title:          AdminConfig.instance.app_name,
        version:        "1",
        termsOfService: (Rails.application.routes.url_helpers.static_page_url(name: terms.name) if terms&.available?(User.anonymous)),
        license:        { name: "MIT", url: "https://opensource.org/licenses/MIT" },
      }.compact
    end

    # it's set before it's built so schemas can include themselves
    def component(name)
      unless @schemas.key?(name)
        @schemas[name] = nil
        @schemas[name] = yield
      end
      ref(:schemas, name)
    end

    def value_schemas
      {
        NumericSearch:     { type: "string", description: "A number (`5`), a list (`1,2,3`), or a range (`>5`, `>=5`, `<5`, `<=5`, `1..5`).", examples: %w[5 1,2,3 >=5 1..5] },
        DateSearch:        { type: "string", description: "A date (`2026-01-31`), an age (`3_days_ago`), or a range of either (`>2026-01-31`, `2026-01-01..2026-01-31`).", examples: %w[2026-01-31 >3_days_ago 2026-01-01..2026-01-31] },
        DTextResponse:     Fields.new(self) do
          field(:html, :string)
          field(:posts, :object, "The posts in the html, by their ID.")
        end.to_h,
        BlacklistResponse: Fields.new(self) do
          field(:blacklisted_tags, :string)
          field(:filters, [:object], "The blacklist's lines, without comments. Matches are their indexes.") do
            field(:text, :string)
            field(:key, :string, "Identifies the line in the blacklist_disabled cookie.")
          end
          field(:matches, :object, "The indexes of the filters each post matches, by the post's ID.", additionalProperties: { type: "array", items: { type: "integer" } })
        end.to_h,
      }
    end

    def parameters
      config = AdminConfig.instance
      {
        limit: { name: "limit", in: "query", description: "How many results to return.", schema: { type: "integer", minimum: 0, maximum: config.max_per_page } },
        page:  { name: "page", in: "query", description: "A page number up to #{config.max_numbered_pages}. Use `b123` or `a123` for the results before or after an ID.", schema: { type: "string", pattern: '^([ab]?\d+)$' } },
      }
    end

    def responses
      failed = { type: "boolean", enum: [false] }
      {
        NotFound:      response("Not Found", success: failed, reason: { type: "string" }),
        AccessDenied:  response("Access Denied", success: failed, reason: { type: "string" }),
        MessageError:  response("Error", success: failed, message: { type: "string" }, code: { type: %w[string null] }),
        ExpectedError: response("Invalid Input Data", errors: { type: "object", additionalProperties: { type: "array", items: { type: "string" } }, examples: [{ key: ["the error"] }] }),
      }
    end

    def response(description, **properties)
      { description: description, content: { "application/json" => { schema: { type: "object", required: properties.keys.map(&:to_s), properties: properties } } } }
    end
  end
end
