# frozen_string_literal: true

module ArchiveImports
  # what's known about a file, files are the ones next to it that it came from, like 1234.jpg.json or 1234.txt
  Metadata = Struct.new(:tag_string, :source, :description, :e621_id, :parent_e621_id, :e621_pool_ids, :files, keyword_init: true) do
    def initialize(**)
      super
      self.e621_pool_ids ||= []
      self.files ||= []
    end

    # the first reader that knows something about it, see ArchiveImports.add_reader
    def self.for(path, import = nil)
      ArchiveImports.sorted_readers.each do |reader|
        metadata = reader.block.call(path, import)
        return metadata if metadata
      end
      new(tag_string: "tagme")
    end

    def self.sidecar(path, ext)
      [Pathname.new("#{path}.#{ext}"), path.sub_ext(".#{ext}")].find(&:file?)
    end

    def self.read_json(path)
      file = sidecar(path, "json")
      [file, JSON.parse(file.read)] if file
    rescue JSON::ParserError
      nil
    end

    # gallery-dl's metadata for e621 posts, the import is for the categories of new tags in e621's newer format
    def self.from_e621_json(path, import)
      file, data = read_json(path)
      return unless E621Post.format?(data)
      E621Post.add_tag_categories([data], import.e621_client) if import
      E621Post.new(data).metadata.tap { |metadata| metadata.files = [file] }
    end

    # one tag per line, or space separated if there's only one line
    def self.from_text(path)
      file = sidecar(path, "txt")
      return unless file
      lines = file.read.lines.map(&:strip).compact_blank
      lines = lines.first.split if lines.one?
      tags = lines.map { |line| line.tr(" ", "_") }
      new(tag_string: tags.presence&.join(" ") || "tagme", files: [file])
    end

    # other sites' metadata from gallery-dl, with a list of tags
    def self.from_tags_json(path)
      file, data = read_json(path)
      tags = Array(data["tags"]).grep(String) if data.is_a?(Hash)
      new(tag_string: tags.join(" "), files: [file]) if tags.present?
    end
  end
end
