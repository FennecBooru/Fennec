# frozen_string_literal: true

module ArchiveImports
  # a post from e621's api, or the metadata gallery-dl saves for one
  class E621Post
    RATINGS = %w[s q e].freeze
    # by e621's numbers
    CATEGORIES = %w[general artist contributor copyright character species invalid meta lore].freeze

    def self.format?(data)
      return false unless data.is_a?(Hash) && data["id"].is_a?(Integer)
      data["tags"].is_a?(Hash) || (data["tags"].is_a?(Array) && data["files"].is_a?(Hash))
    end

    # newer posts only have a list of tags, these are the categories of the ones that aren't here yet
    def self.add_tag_categories(posts, client)
      lists = posts.select { |post| post["tags"].is_a?(Array) }
      names = lists.flat_map { |post| post["tags"] }.uniq
      names -= Tag.where(name: names).pluck(:name)
      return if names.empty?
      categories = client.tag_categories(names).transform_values { |category| CATEGORIES[category] }.compact_blank.reject { |_, category| category == "general" }
      lists.each { |post| post["tag_categories"] = categories.slice(*post["tags"]) }
    end

    def initialize(data)
      @data = data
    end

    def id
      @data["id"]
    end

    def parent_id
      @data.dig("relationships", "parent_id")
    end

    def md5
      @data.dig("file", "md5") || @data.dig("files", "meta", "md5")
    end

    def file_url
      @data.dig("file", "url") || @data.dig("files", "original", "url")
    end

    # { category => names }
    def tags
      return @data["tags"].select { |_, list| list.is_a?(Array) } if @data["tags"].is_a?(Hash)
      categories = @data["tag_categories"] || {}
      @data["tags"].group_by { |name| categories[name] || "general" }
    end

    def pool_ids
      Array(@data["pools"]).grep(Integer)
    end

    def unavailable_reason
      return "Deleted on e621" if @data.dig("flags", "deleted")
      "e621 didn't give its file, it might need an API key"
    end

    def metadata
      Metadata.new(tag_string: tag_string, source: source, description: description, e621_id: id, parent_e621_id: parent_id, e621_pool_ids: pool_ids, files: [])
    end

    def rating
      @data["rating"] if RATINGS.include?(@data["rating"])
    end

    # new tags get e621's category, ones that are already here keep theirs
    def tag_string
      names = tags.flat_map do |category, list|
        list.map { |name| [Tag.normalize_name(name), category] }
      end.uniq(&:first)
      existing = Tag.where(name: names.map(&:first)).pluck(:name).to_set
      tags = names.map do |name, category|
        next name if category == "general" || existing.include?(name) || !TagCategory.mapping.key?(category)
        "#{category}:#{name}"
      end
      tags << "rating:#{rating}" if rating
      tags.join(" ")
    end

    def source
      host = @data["category"] == "e926" ? "e926.net" : "e621.net"
      ["https://#{host}/posts/#{id}", *@data["sources"]].uniq.join("\n")
    end

    def description
      @data["description"].to_s.first(AdminConfig.instance.post_description_max_size)
    end
  end
end
