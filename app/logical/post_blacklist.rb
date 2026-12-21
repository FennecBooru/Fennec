# frozen_string_literal: true

# Matches posts against a user's blacklist. Each post gets the indexes of the lines it matches,
# the client only toggles visibility for them.
class PostBlacklist
  DISABLED_COOKIE = "blacklist_disabled"
  ANONYMOUS_COOKIE = "anonymous_blacklist"
  # transparent gif, the blacklisted image is a background on it
  PLACEHOLDER_SRC = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7"

  Line = Struct.new(:text, :key, :tokens, :optional) do
    def match?(post, user)
      return false unless tokens.all? { |token| token.match?(post, user) }
      optional.empty? || optional.any? { |token| token.match?(post, user) }
    end
  end

  # lines are only checked against posts that have their key tag, or a tag starting with their
  # wildcard's prefix. Lines with neither are always checked
  Compiled = Struct.new(:lines, :by_tag, :by_prefix, :max_prefix, :always)

  CACHE_SIZE = 100
  @cache = {}
  @cache_lock = Mutex.new

  attr_reader(:text, :user)

  def self.current(user)
    cached = RequestStore[:post_blacklist]
    # RequestStore isn't cleared outside of requests
    return cached if cached&.user == user

    cookies = RequestStore[:post_blacklist_cookies] || {}
    text = user.blacklisted_tags
    text = cookies[:anonymous] if user.is_anonymous? && !cookies[:anonymous].nil?
    RequestStore[:post_blacklist] = new(text, user, disabled: cookies[:disabled])
  end

  def self.store_cookies(cookies)
    RequestStore[:post_blacklist_cookies] = {
      disabled:  cookies[DISABLED_COOKIE],
      anonymous: cookies[ANONYMOUS_COOKIE],
    }
  end

  # parsed blacklists are kept between requests
  def self.compile(text)
    key = Digest::MD5.hexdigest(text)
    compiled = @cache_lock.synchronize do
      found = @cache.delete(key)
      @cache[key] = found if found
    end
    return compiled if compiled

    compiled = parse(text)
    @cache_lock.synchronize do
      @cache[key] = compiled
      @cache.shift while @cache.size > CACHE_SIZE
    end
    compiled
  end

  def self.parse(text)
    compiled = Compiled.new([], {}, {}, 0, [])
    text.split(/(?:\r|\n)+/).each do |raw|
      raw = raw.strip
      next if raw.empty? || raw.start_with?("#")
      line_text = raw.downcase.sub(/ #.*$/, "")

      tokens = line_text.split.uniq.map { |word| Token.new(word) }
      optional, required = tokens.partition(&:optional)
      index = compiled.lines.size
      compiled.lines << Line.new(line_text, Digest::MD5.hexdigest(line_text)[0, 8], required, optional).freeze

      key_tag = required.find { |token| token.type == "tag" && !token.inverted }
      key_wildcard = required.find { |token| token.type == "wildcard" && !token.inverted && token.prefix.present? }
      if key_tag
        (compiled.by_tag[key_tag.value] ||= []) << index
      elsif key_wildcard
        (compiled.by_prefix[key_wildcard.prefix] ||= []) << index
        compiled.max_prefix = [compiled.max_prefix, key_wildcard.prefix.length].max
      elsif optional.any? && optional.all? { |token| token.type == "tag" && !token.inverted }
        # one of them has to match
        optional.each { |token| (compiled.by_tag[token.value] ||= []) << index }
      else
        compiled.always << index
      end
    end
    compiled.freeze
  end

  # disabled is the toggle cookie: dot separated keys of disabled lines, or with a leading ! the
  # keys of the only enabled ones
  def initialize(text, user, disabled: nil)
    @text = text.to_s
    @user = user
    @compiled = self.class.compile(@text)
    @matches = {}
    parse_disabled(disabled.to_s)
  end

  delegate(:lines, to: :@compiled)

  def raw_lines
    text.split(/(?:\r|\n)+/)
  end

  # for the toggles, in index order
  def filters
    lines.map { |line| { text: line.text, key: line.key } }
  end

  def matches(post)
    return [] if lines.empty?
    @matches[post.id] ||= candidates(post).select { |index| lines[index].match?(post, user) }
  end

  def hidden?(post)
    matches(post).any? { |index| @enabled[index] }
  end

  def thumbnail_classes(post)
    found = matches(post)
    return [] if found.empty?
    found.any? { |index| @enabled[index] } ? %w[filter-matches blacklisted] : %w[filter-matches]
  end

  # empty for posts that don't match, so the client knows to update them when the blacklist changes
  def data_attribute(post)
    matches(post).join(" ")
  end

  private

  def candidates(post)
    compiled = @compiled
    found = compiled.always.dup
    post.tag_array.each do |tag|
      indexes = compiled.by_tag[tag]
      found.concat(indexes) if indexes
      next if compiled.max_prefix == 0
      1.upto([tag.length, compiled.max_prefix].min) do |length|
        indexes = compiled.by_prefix[tag[0, length]]
        found.concat(indexes) if indexes
      end
    end
    found.uniq.sort
  end

  def parse_disabled(value)
    inverted = value.start_with?("!")
    keys = value.delete_prefix("!").split(".").to_set
    @enabled = lines.map { |line| keys.include?(line.key) == inverted }
  end

  class Token
    TYPES = %w[
      tag tagcount id status rating type width height filesize score favcount fav
      votedup upvote upvoted voteup voteddown downvote downvoted votedown voted vote
      uploader uploaderid pool
    ].freeze
    UP_VOTES = %w[votedup upvote upvoted voteup].freeze
    DOWN_VOTES = %w[voteddown downvote downvoted votedown].freeze
    COMPARISONS = { "<=" => "<=", ">=" => ">=", "=<" => "<=", "=>" => ">=", "<" => "<", ">" => ">" }.freeze
    INTEGER_TYPES = %w[tagcount id width height score favcount uploaderid].freeze

    attr_reader(:type, :value, :comparison, :optional, :inverted, :prefix)

    def initialize(raw)
      @optional = false
      @inverted = false
      while raw.start_with?("~", "-")
        @optional ||= raw.start_with?("~")
        @inverted ||= raw.start_with?("-")
        raw = raw[1..]
      end

      prefix, rest = raw.split(":", 2)
      @type = rest && TYPES.include?(prefix) ? prefix : "tag"
      if @type == "tag"
        @comparison = "="
        @value = raw
        if raw.include?("*")
          @type = "wildcard"
          @prefix = raw[/\A[^*]*/]
          @prefix_only = raw.count("*") == 1 && raw.end_with?("*")
          @value = Regexp.new("\\A#{Regexp.escape(raw).gsub('\*', '.*')}\\z")
        end
        return
      end

      parse_value(rest)
    end

    def match?(post, user)
      result = test(post, user)
      inverted ? !result : result
    end

    private

    def parse_value(raw)
      if raw.include?("..")
        if raw.start_with?("..")
          @comparison = "<="
          @value = normalize(raw[2..])
        elsif raw.end_with?("..")
          @comparison = ">="
          @value = normalize(raw[..-3])
        else
          parts = raw.split("..", -1)
          @comparison = ".."
          @value = parts.size == 2 ? parts.map { |part| normalize(part) } : [nil, nil]
        end
        return
      end

      operator = raw[/\A[<>=]{1,2}/]
      @comparison = COMPARISONS.fetch(operator, "=")
      raw = raw[operator.length..] if operator && @comparison != "="
      @value = normalize(raw)

      if type == "uploader" && @value.start_with?("!")
        @uploader_id = parse_int(@value[1..]) || -1
      elsif type == "filesize" && @comparison == "="
        # the same 5% fudging as the filesize metatag
        @comparison = ".."
        @value = [(@value * 0.95).truncate, (@value * 1.05).truncate]
      end
    end

    def normalize(raw)
      case type
      when *INTEGER_TYPES then parse_int(raw)
      when "rating" then parse_rating(raw)
      when "filesize" then parse_filesize(raw)
      else raw
      end
    end

    def parse_int(raw)
      raw[/\A[-+]?\d+/]&.to_i
    end

    def parse_rating(raw)
      case raw
      when "s", "safe" then "s"
      when "q", "questionable" then "q"
      when "e", "explicit" then "e"
      else "x"
      end
    end

    def parse_filesize(raw)
      case raw
      when /\A(\d+)b?\z/ then $1.to_i
      when /\A(\d+)kb\z/ then $1.to_i * 1024
      when /\A(\d+)mb\z/ then $1.to_i * 1_048_576
      else 0
      end
    end

    def test(post, user)
      case type
      when "tag" then post.tag_array.include?(value)
      when "wildcard" then post.tag_array.any? { |tag| tag.start_with?(prefix) && (@prefix_only || value.match?(tag)) }
      when "tagcount" then compare(post.tag_array.size)
      when "id" then compare(post.id)
      when "status" then post.status_flags.split.include?(value)
      when "rating" then post.rating == value
      when "type" then post.file_ext == value
      when "width" then compare(post.image_width)
      when "height" then compare(post.image_height)
      when "filesize" then compare(post.file_size)
      when "score" then compare(post.score)
      when "favcount" then compare(post.fav_count)
      # the value is ignored, these are always for the current user
      when "fav" then post.is_favorited?(user)
      when *UP_VOTES then post.own_vote(user).to_i > 0
      when *DOWN_VOTES then post.own_vote(user).to_i < 0
      when "voted", "vote" then post.own_vote(user).to_i != 0
      when "uploader"
        return post.uploader_id == @uploader_id if @uploader_id
        post.uploader_name.to_s.downcase == value
      when "uploaderid" then compare(post.uploader_id)
      when "pool" then post.pool_ids.include?(parse_int(value) || 0)
      else false
      end
    end

    def compare(actual)
      return false if actual.nil?
      return false if comparison == ".." ? value.any?(&:nil?) : value.nil?
      case comparison
      when "=" then actual == value
      when "<" then actual < value
      when "<=" then actual <= value
      when ">" then actual > value
      when ">=" then actual >= value
      when ".." then actual.between?(value[0], value[1])
      else false
      end
    end
  end
end
