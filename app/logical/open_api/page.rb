# frozen_string_literal: true

module OpenApi
  # The documentation page at /api, built when the server starts since the spec takes a while to make.
  # The settings change what's in it, so it's built again after they're changed.
  module Page
    module_function

    # each test process has its own, see test_helper
    def directory
      Rails.env.test? ? Rails.root.join("tmp/openapi-test-p#{Process.pid}") : Rails.root.join("tmp/openapi")
    end

    def html_path
      directory.join("index.html")
    end

    def spec_path
      directory.join("openapi.json")
    end

    def version_path
      directory.join("version")
    end

    def build!
      spec = Spec.new.to_json
      # json_escape makes it safe to put in a script tag, escaping it for html would break the json
      embedded = ERB::Util.json_escape(spec).html_safe # rubocop:disable Rails/OutputSafety
      html = ApplicationController.render(template: "api_documentation/show", layout: false, locals: { spec: embedded, title: AdminConfig.instance.app_name })
      FileUtils.mkdir_p(directory)
      write(spec_path, spec)
      write(html_path, html)
      write(version_path, version)
      @built = true
    end

    # this module is replaced when code is reloaded, so in development it's built again after any change. Views aren't code
    def stale?
      return true if Rails.env.development? && (!@built || template_path.mtime > html_path.mtime)
      !version_path.exist? || version_path.read != version
    end

    def template_path
      Rails.root.join("app/views/api_documentation/show.html.erb")
    end

    def version
      AdminConfig.instance.updated_at.to_f.to_s
    end

    # so it's never read while half written
    def write(path, content)
      temporary = "#{path}.#{Process.pid}.#{Thread.current.object_id}"
      File.write(temporary, content)
      File.rename(temporary, path)
    end
  end
end
