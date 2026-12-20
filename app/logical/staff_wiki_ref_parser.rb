# frozen_string_literal: true

# Turns pasted links to users, artists, and staff wiki pages into references
class StaffWikiRefParser
  Result = Struct.new(:references, :failures)

  # the host and anything after the id are optional
  URL_PATTERN = %r{/(users|artists|staff_wiki)/([^/?#\s]+)}i
  SEGMENT_TYPES = {
    "users"      => "User",
    "artists"    => "Artist",
    "staff_wiki" => "StaffWiki",
  }.freeze

  def self.parse(text)
    new(text).parse
  end

  def initialize(text)
    @text = text.to_s
  end

  def parse
    references = []
    failures = []

    @text.split(/\s+/).compact_blank.each do |token|
      match = token.match(URL_PATTERN)
      type = SEGMENT_TYPES[match[1].downcase] if match
      if type.nil? || StaffWikiRef.types.exclude?(type)
        failures << { input: token, reason: "not a recognized link" }
        next
      end

      id = resolve(type, URI.decode_uri_component(match[2]))
      if id
        references << { related_type: type, related_id: id }
      else
        failures << { input: token, reason: "no matching #{type.titleize.downcase}" }
      end
    end

    Result.new(references, failures)
  end

  private

  # users and artists can also be linked to by name
  def resolve(type, identifier)
    return type.constantize.where(id: identifier).pick(:id) if identifier.match?(/\A\d+\z/)

    case type
    when "User"
      User.name_to_id(identifier)
    when "Artist"
      Artist.named(identifier)&.id
    end
  end
end
