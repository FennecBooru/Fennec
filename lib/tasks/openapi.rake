# frozen_string_literal: true

namespace(:openapi) do
  desc("Build the API documentation page, which the server does when it starts")
  task(build: :environment) do
    OpenApi::Page.build!
    puts("Built #{OpenApi::Page.html_path}")
  end
end
