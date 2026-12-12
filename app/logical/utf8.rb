# frozen_string_literal: true

# Header values arrive as binary, where scrub does nothing, and invalid bytes break Postgres and JSON
module Utf8
  def self.clean(value)
    return if value.nil?
    value.to_s.dup.force_encoding(Encoding::UTF_8).scrub("")
  end

  def self.deep_clean(value)
    case value
    when String then clean(value)
    when Hash then value.to_h { |k, v| [deep_clean(k), deep_clean(v)] }
    when Array then value.map { |v| deep_clean(v) }
    else value
    end
  end
end
