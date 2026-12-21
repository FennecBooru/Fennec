# frozen_string_literal: true

module Sources
  module Alternates
    class Tumblr < Base
      def force_https?
        true
      end

      def domains
        %w[tumblr.com]
      end

      def original_url
        unless @parsed_url.query_values.nil?
          query_values = @parsed_url.query_values
          query_values.delete("source")
          # redirect_to is a client side no-op
          query_values.delete("redirect_to")
          @parsed_url.query_values = query_values.presence
        end

        @url = @parsed_url.to_s
      end
    end
  end
end
