# frozen_string_literal: true

module ArchiveImports
  # e621 allows two requests a second, this waits a second between them
  class E621Client
    class Error < StandardError; end

    URL = "https://e621.net"
    cattr_accessor(:interval, default: 1)
    cattr_accessor(:page_size, default: 320)

    # yields each page of posts, newest first
    def each_page(query)
      before = nil
      loop do
        response = get("/posts.json", tags: query, limit: page_size, page: before && "b#{before}")
        # newer responses are only the array
        posts = response.is_a?(Hash) ? response["posts"] : response
        yield(posts) if posts.any?
        break if posts.size < page_size
        before = posts.pluck("id").min
      end
    end

    # { name => category number }, empty when e621 can't be reached so folder imports still work offline
    def tag_categories(names)
      return {} if @unreachable
      names.each_slice(100).flat_map do |slice|
        get("/tags.json", "search[name]" => slice.join(","), :limit => 320)
      end.grep(Hash).to_h { |tag| [tag["name"], tag["category"]] }
    rescue Faraday::ConnectionFailed, Faraday::TimeoutError
      @unreachable = true
      {}
    end

    def pool(id)
      get("/pools/#{id}.json")
    end

    def download(url)
      file = Tempfile.new("archive-import", binmode: true)
      throttle
      response = Faraday.new(request: { timeout: 300, open_timeout: 10 }, headers: { user_agent: user_agent }).get(url) do |request|
        request.options.on_data = proc { |chunk, _size, env| file.write(chunk) if env.status == 200 }
      end
      raise(Error, "e621 returned #{response.status} for #{url}") unless response.success?
      file.tap(&:rewind)
    rescue StandardError
      file&.close!
      raise
    end

    def user_agent
      user = Fennec.config.archive_import_e621_user
      "#{Fennec.config.user_agent} archive import#{" (by #{user} on e621)" if user.present?}"
    end

    private

    def get(path, params = {})
      throttle
      response = connection.get(path, params.compact)
      raise(Error, "e621 returned #{response.status} for #{path}") unless response.success?
      JSON.parse(response.body)
    end

    def connection
      @connection ||= Faraday.new(url: URL, request: { timeout: 30, open_timeout: 10 }, headers: { user_agent: user_agent }) do |faraday|
        user = Fennec.config.archive_import_e621_user
        key = Fennec.config.archive_import_e621_api_key
        faraday.request(:authorization, :basic, user, key) if user.present? && key.present?
      end
    end

    def throttle
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      wait = @last_request && (@last_request + interval - now)
      sleep(wait) if wait&.positive?
      @last_request = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
