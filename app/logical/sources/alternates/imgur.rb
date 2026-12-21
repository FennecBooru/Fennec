# frozen_string_literal: true

module Sources
  module Alternates
    class Imgur < Base
      def force_https?
        true
      end

      def domains
        %w[imgur.com]
      end

      def original_url
        # Convert mobile URLs to base ones
        @parsed_url.host = "imgur.com" if @parsed_url.host == "m.imgur.com"
        @url = @parsed_url.to_s
      end
    end
  end
end
