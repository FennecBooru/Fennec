# frozen_string_literal: true

require("test_helper")

class OpenApiTest < ActiveSupport::TestCase
  def operation(verb: "get", path_params: [], action: :index, &)
    controller = Class.new do
      extend(OpenApi::Documentable)

      def self.controller_path
        "stars/versions"
      end

      openapi("Summary", &)
      define_method(action) { nil }
    end
    definition = OpenApi::Documentable.find(controller, action)
    OpenApi::Operation.new(@spec, controller: controller, action: action, verb: verb, path_params: path_params, definition: definition).to_h
  end

  def parameters(operation)
    operation[:parameters].select { |param| param.key?(:name) }.index_by { |param| param[:name] }
  end

  setup { @spec = OpenApi::Spec.new }

  context("The spec") do
    should("not have references to missing components") do
      spec = JSON.parse(@spec.to_json)
      missing = spec.to_json.scan(%r{"#/components/(\w+)/(\w+)"}).uniq.reject { |type, name| spec.dig("components", type, name) }

      assert_empty(missing)
    end

    should("have a route for everything that's documented") do
      Rails.application.eager_load!
      routes = OpenApi::Spec.routes.to_set { |controller, action| [controller, action.to_sym] }
      # base classes have no routes of their own, and subclasses can remove actions they share
      routed = routes.to_set(&:first)
      missing = ApplicationController.descendants.select { |controller| controller.name && routed.include?(controller.controller_path) }.flat_map do |controller|
        actions = controller.ancestors.select { |owner| owner.respond_to?(:openapi_definitions) }.flat_map { |owner| owner.openapi_definitions.keys }
        actions.select { |action| controller.action_methods.include?(action.to_s) }.map { |action| [controller.controller_path, action] }
      end.reject { |route| routes.include?(route) }

      assert_empty(missing)
    end

    should("document every route that can be used with api keys") do
      Rails.application.eager_load!

      assert_empty(OpenApi::Coverage.undocumented, "Add an openapi block, or openapi_skip for pages")
    end

    should("be built again when the settings change") do
      OpenApi::Page.build!

      assert_not(OpenApi::Page.stale?)
      assert_includes(OpenApi::Page.html_path.read, "openapi-spec")
      assert_equal(OpenApi::Spec.new.to_json, OpenApi::Page.spec_path.read)
      AdminConfig.any_instance.stubs(:updated_at).returns(1.day.from_now)

      assert_predicate(OpenApi::Page, :stale?)
    end
  end

  context("openapi") do
    should("raise if it isn't followed by a method") do
      assert_raises(ArgumentError) do
        Class.new do
          extend(OpenApi::Documentable)

          openapi("First")
          openapi("Second")
        end
      end
    end

    should("work in included modules") do
      mod = Module.new do
        extend(OpenApi::Documentable)

        openapi("In Module")
        define_method(:show) { nil }
      end
      controller = Class.new(ApplicationController) { include(mod) }

      assert_equal("In Module", OpenApi::Documentable.find(controller, :show).summary)
    end

    should("need a response") do
      assert_raises(ArgumentError) { operation }
    end

    should("set the tag, login, and path params") do
      result = operation(verb: "put", path_params: %i[id name]) { returns(204) }

      assert_equal(["Star Versions"], result[:tags])
      assert_equal([{ basicAuth: [] }], result[:security])
      assert_equal("integer", parameters(result)["id"][:schema][:type])
      assert_equal("string", parameters(result)["name"][:schema][:type])
      assert_nil(operation { returns(204) }[:security])
    end
  end

  context("search") do
    should("use the types from the query dsl") do
      params = parameters(operation { search(IpBan) && returns([IpBan]) })

      assert_equal(@spec.ref(:schemas, :NumericSearch), params["search[id]"][:schema])
      assert_equal(@spec.ref(:schemas, :DateSearch), params["search[created_at]"][:schema])
      assert_includes(params["search[order]"][:schema][:enum], "id_asc")
      assert_equal("deepObject", params["search[creator]"][:style])
    end

    should("raise for params without a type") do
      IpBanPolicy.any_instance.stubs(:permitted_search_params).returns(%i[id unknown])

      assert_raises(OpenApi::UnknownType) { operation { search(IpBan) } }
      params = parameters(operation do
        search(IpBan) { field(:unknown, :boolean) }
        returns(204)
      end)

      assert_equal({ type: "boolean" }, params["search[unknown]"][:schema])
    end
  end

  context("body") do
    should("support arrays of objects") do
      schema = operation(verb: "post") do
        body([:object]) { field(:id, :integer) }
        returns(204)
      end.dig(:requestBody, :content, "application/json", :schema)

      assert_equal({ type: "array", items: { type: "object", required: ["id"], properties: { id: { type: "integer" } } } }, schema)
    end
  end

  context("custom search fields") do
    should("use the type from the query dsl") do
      search = OpenApi::Search.new(@spec, IpBan)
      search.stubs(:dsl).returns({ fields: [[:id, nil, ->(q, _v) { q }, nil, { type: :integer }], [:created_at, nil, ->(q, _v) { q }, nil, { type: nil }]], associations: [] })
      IpBanPolicy.any_instance.stubs(:permitted_search_params).returns(%i[id created_at])

      assert_equal({ id: { type: "integer" }, created_at: { type: "string" } }, search.to_h)
    end
  end

  context("responses") do
    should("add fields to a model") do
      schema = operation { returns([IpBan]) { field(:extra, :string) } }.dig(:responses, 200, :content, "application/json", :schema)

      assert_equal(@spec.ref(:schemas, :IpBan), schema.dig(:items, :allOf, 0))
      assert_equal({ extra: { type: "string" } }, schema.dig(:items, :allOf, 1, :properties))
    end
  end

  context("types") do
    should("convert") do
      assert_equal({ type: "array", items: { type: "string" } }, OpenApi::Types.schema(@spec, [:string]))
      assert_equal({ anyOf: [{ type: "integer" }, { type: "string" }] }, OpenApi::Types.schema(@spec, %i[integer string]))
      assert_equal({ type: %w[string null], enum: ["a", nil] }, OpenApi::Types.schema(@spec, :string, enum: %w[a], nullable: true))
    end
  end
end
