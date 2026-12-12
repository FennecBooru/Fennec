# frozen_string_literal: true

module Middleware
  # Rack applies these limits to urlencoded form bodies, but Rails parses GET query strings and JSON bodies itself
  # and skips them. config/initializers/request_limits.rb applies them everywhere, this caps the size of request
  # bodies. Uploads are multipart, so they keep nginx's limit.
  class RequestLimits
    BYTESIZE_LIMIT = 4.megabytes
    PARAMS_LIMIT = 4096
    DEPTH_LIMIT = 32

    # Counts every hash entry and array element at any depth, like Rack counts every form pair
    def self.params_limit_exceeded?(data)
      count = 0
      stack = [data]
      until stack.empty?
        children = case (node = stack.pop)
                   when Hash then node.values
                   when Array then node
                   else next
                   end
        count += children.size
        return true if count > PARAMS_LIMIT
        stack.concat(children)
      end
      false
    end

    def initialize(app)
      @app = app
    end

    def call(env)
      content_type = env["CONTENT_TYPE"].to_s.downcase
      return @app.call(env) if content_type.include?("multipart/form-data")
      return too_large(content_type) if env["CONTENT_LENGTH"].to_i > BYTESIZE_LIMIT

      # bodies sent without a length are read here, up to the limit
      if env["CONTENT_LENGTH"].blank? && env["rack.input"] && content_type.present?
        body = env["rack.input"].read(BYTESIZE_LIMIT + 1) || ""
        return too_large(content_type) if body.bytesize > BYTESIZE_LIMIT
        env["rack.input"] = StringIO.new(body)
        env["CONTENT_LENGTH"] = body.bytesize.to_s
      end

      @app.call(env)
    end

    private

    def too_large(content_type)
      if content_type.include?("application/json")
        [413, { "content-type" => "application/json" }, [{ success: false, message: "Request body too large", code: nil }.to_json]]
      else
        [413, { "content-type" => "text/plain" }, ["Request Entity Too Large"]]
      end
    end
  end
end
