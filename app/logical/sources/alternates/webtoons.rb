# frozen_string_literal: true

module Sources
  module Alternates
    class Webtoons < Base
      def force_https?
        true
      end

      def domains
        %w[webtoons.com]
      end

      def original_url
        # Convert mobile URLs to base ones
        @parsed_url.host = "www.webtoons.com" if @parsed_url.host == "m.webtoons.com"
        @url = @parsed_url.to_s
      end
    end
  end
end
