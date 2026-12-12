# frozen_string_literal: true

require("test_helper")

class RequestLimitsTest < ActionDispatch::IntegrationTest
  LIMITS = Middleware::RequestLimits

  context("GET query strings") do
    # these fail while routing, before the controller, so it's rails' own 400 page that answers them
    setup do
      @rejected = ->(url) do
        error = assert_raises(ActionController::BadRequest) { get(url) }
        assert_equal(400, ActionDispatch::ExceptionWrapper.status_code_for_exception(error.class.name))
      end
    end

    should("accept the maximum number of parameters") do
      get("#{keyboard_shortcuts_path}?#{(1..LIMITS::PARAMS_LIMIT).map { |i| "a#{i}=1" }.join('&')}")

      assert_response(:success)
    end

    should("reject too many parameters") do
      @rejected.call("#{keyboard_shortcuts_path}?#{(1..(LIMITS::PARAMS_LIMIT + 1)).map { |i| "a#{i}=1" }.join('&')}")
    end

    # the base key counts as one level
    should("accept parameters nested up to the limit") do
      get("#{keyboard_shortcuts_path}?a#{'[a]' * (LIMITS::DEPTH_LIMIT - 1)}=1")

      assert_response(:success)
    end

    should("reject parameters nested deeper than the limit") do
      @rejected.call("#{keyboard_shortcuts_path}?a#{'[a]' * LIMITS::DEPTH_LIMIT}=1")
    end
  end

  context("JSON bodies") do
    # anonymous, so the controller answers 403 once the params have parsed
    setup do
      @post_json = ->(body) { post(dtext_preview_path(format: :json), params: body, headers: { "CONTENT_TYPE" => "application/json" }) }
      @object = ->(count) { (1..count).to_h { |i| ["a#{i}", 1] } }
    end

    should("accept the maximum number of parameters") do
      @post_json.call(@object.call(LIMITS::PARAMS_LIMIT).to_json)

      assert_response(:forbidden)
    end

    should("reject too many parameters") do
      @post_json.call(@object.call(LIMITS::PARAMS_LIMIT + 1).to_json)

      assert_response(:bad_request)
    end

    should("count nested parameters and array elements") do
      @post_json.call({ a: @object.call(LIMITS::PARAMS_LIMIT) }.to_json)

      assert_response(:bad_request)

      @post_json.call({ ids: Array.new(LIMITS::PARAMS_LIMIT, 1) }.to_json)

      assert_response(:bad_request)

      @post_json.call(Array.new(LIMITS::PARAMS_LIMIT + 1, 1).to_json)

      assert_response(:bad_request)
    end

    should("reject nesting deeper than the limit") do
      depth = LIMITS::DEPTH_LIMIT + 1
      @post_json.call("#{'[' * depth}1#{']' * depth}")

      assert_response(:bad_request)
    end
  end

  context("request bodies") do
    should("reject oversized non-multipart bodies") do
      post(dtext_preview_path(format: :json), params: { body: "a" * (LIMITS::BYTESIZE_LIMIT + 1) }.to_json, headers: { "CONTENT_TYPE" => "application/json" })

      assert_response(:content_too_large)
      assert_equal("Request body too large", response.parsed_body["message"])

      post(dtext_preview_path, params: { body: "a" * (LIMITS::BYTESIZE_LIMIT + 1) })

      assert_response(:content_too_large)
    end

    should("not cap multipart bodies") do
      post(dtext_preview_path(format: :json), params: { body: "a" * (LIMITS::BYTESIZE_LIMIT + 1) }, headers: { "CONTENT_TYPE" => "multipart/form-data" })

      assert_response(:forbidden)
    end
  end

  context("GET parameters") do
    should("reject values longer than the limit, including ones moved there by a method override") do
      value = "a" * (ApplicationController::MAX_GET_PARAMETER_LENGTH + 1)
      post(keyboard_shortcuts_path, params: { tags: value }, headers: { "X-HTTP-Method-Override" => "GET" })

      assert_response(:unprocessable_content)

      post(keyboard_shortcuts_path, params: { search: { names: [value] } }, headers: { "X-HTTP-Method-Override" => "GET" })

      assert_response(:unprocessable_content)
    end

    should("allow values up to the limit") do
      post(keyboard_shortcuts_path, params: { tags: "a" * ApplicationController::MAX_GET_PARAMETER_LENGTH }, headers: { "X-HTTP-Method-Override" => "GET" })

      assert_response(:success)
    end
  end

  context("queries too complex to run") do
    should("answer a regex timeout with 422") do
      ApplicationController.any_instance.stubs(:normalize_search).raises(Regexp::TimeoutError)
      get(keyboard_shortcuts_path(format: :json))

      assert_response(:unprocessable_content)
    end

    should("answer the search clause limit with 422") do
      ApplicationController.any_instance.stubs(:normalize_search).raises(Elastic::Transport::Transport::Errors::BadRequest, "[400] too_many_nested_clauses: Query contains too many nested clauses; maxClauseCount is set to 4096")
      get(keyboard_shortcuts_path(format: :json))

      assert_response(:unprocessable_content)
    end

    should("still answer other search errors with 500") do
      ApplicationController.any_instance.stubs(:normalize_search).raises(Elastic::Transport::Transport::Errors::BadRequest, "[400] parsing_exception")
      get(keyboard_shortcuts_path(format: :json))

      assert_response(:internal_server_error)
    end
  end
end
