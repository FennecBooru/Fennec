# frozen_string_literal: true

module TestHelpers
  module OpenApiMethods
    def openapi_spec
      @openapi_spec ||= JSON.parse(OpenApi::Spec.new.to_json)
    end

    # the fields that are always there, and the ones only for their level that the user has
    def openapi_fields_for(schema, user)
      restricted = schema["properties"].select do |_name, field|
        level = field["description"].to_s[/(\S+)\+ only\./, 1]
        level && user && user.level >= User::Levels.name_to_id(level.underscore)
      end
      schema["required"] + restricted.keys
    end

    # checks that the first result has every field that's documented, and nothing else
    # included: fields that are only returned by this action, as: who gets the fields everyone does
    # optional: fields that depend on the record
    def assert_matches_openapi(klass, path, included: [], optional: [], as: nil)
      schema = openapi_spec.dig("components", "schemas", klass.name)
      { as => openapi_fields_for(schema, as), create(:owner_user) => schema["properties"].keys }.each do |user, fields|
        reset!
        user ? get_auth(path, user) : get(path)

        assert_response(:success)
        assert_same_elements(fields + included - optional, Array.wrap(response.parsed_body).first.keys - optional)
      end
    end
  end
end
