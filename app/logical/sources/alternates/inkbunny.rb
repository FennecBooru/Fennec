# frozen_string_literal: true

module Sources
  module Alternates
    class Inkbunny < Base
      def force_https?
        true
      end

      def domains
        %w[inkbunny.net metapix.net]
      end

      def original_url
        # Remove anchor
        if @parsed_url.fragment.present?
          @parsed_url.fragment = nil
        end

        # Remove trailing dash
        if @parsed_url.path.present? && @parsed_url.path.end_with?("-")
          @parsed_url.path = @parsed_url.path.chomp("-")
        end

        id = id_from_submission
        return "https://inkbunny.net/s/#{id}" if id

        @url = @parsed_url.to_s
      end

      private

      # https://inkbunny.net/submissionview.php?id=123&page=2
      def id_from_submission
        return nil unless parsed_url&.host == "inkbunny.net" && parsed_url.path == "/submissionview.php"
        id = parsed_url.query_values&.dig("id").to_i
        return nil if id <= 0
        page = parsed_url.query_values["page"].to_i
        page > 1 ? "#{id}-p#{page}" : id
      end
    end
  end
end
