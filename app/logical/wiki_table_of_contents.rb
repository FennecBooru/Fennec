# frozen_string_literal: true

# Adds ids to the headers and sections in rendered DText, and lists them
class WikiTableOfContents
  Entry = Struct.new(:text, :id, :depth)

  NAV_GLYPHS = /[\s^↑⬆▲⇧]+/
  BACK_TO_TOP = %r{<a\b[^>]*href="#top"[^>]*>.*?</a>}m
  TOKENS = %r{
    (?<details><details\b[^>]*>)<summary>(?<title>.*?)</summary> |
    (?<close></details>) |
    <h(?<level>[1-6])(?<attrs>[^>]*)>(?<header>.*?)</h\k<level>>
  }mx

  attr_reader(:html, :entries)

  def initialize(html)
    @entries = []
    @ids = html.scan(/\sid="([^"]*)"/).flatten.to_set
    # the headers and sections we're inside of. Sections don't have a level
    @stack = []
    @html = html.to_str.gsub(TOKENS) { replace(Regexp.last_match) }.html_safe # rubocop:disable Rails/OutputSafety
  end

  private

  def replace(match)
    if match[:details]
      "#{match[:details]}<summary#{add_section(match[:title])}>#{match[:title]}</summary>"
    elsif match[:close]
      @stack.pop while @stack.any? && @stack.last[:level]
      @stack.pop
      match[0]
    else
      level = match[:level]
      "<h#{level}#{match[:attrs]}#{add_header(level.to_i, match[:header], match[:attrs])}>#{match[:header]}</h#{level}>"
    end
  end

  def add_section(title)
    label = clean_label(title)
    parent = @stack.last
    # a section right after a header with the same name is the same entry
    repeated = parent&.dig(:level) && parent[:entry].equal?(@entries.last) && slugify(parent[:entry].text) == slugify(label)
    entry, attribute = add_entry(label) unless repeated
    @stack.push({ entry: entry })
    attribute
  end

  def add_header(level, header, attrs)
    @stack.pop while @stack.last&.dig(:level)&.>=(level)
    existing = header[/<a\b[^>]*\sid="([^"]+)"/, 1] || attrs[/\sid="([^"]+)"/, 1]
    entry, attribute = add_entry(clean_label(header), existing)
    @stack.push({ entry: entry, level: level }) if entry
    attribute
  end

  def add_entry(label, existing = nil)
    slug = slugify(label)
    return if label.blank? || (slug.blank? && existing.blank?)
    id = existing || unique_id("dtext-#{slug}")
    entry = Entry.new(label, id, @stack.count { |frame| frame[:entry] })
    @entries << entry
    [entry, (%( id="#{id}") unless existing)]
  end

  def unique_id(base)
    id = base
    suffix = 0
    id = "#{base}-#{suffix += 1}" until @ids.add?(id)
    id
  end

  def clean_label(html)
    text = CGI.unescapeHTML(html.gsub(BACK_TO_TOP, "").gsub(/<[^>]+>/, ""))
    text.gsub(/\A#{NAV_GLYPHS}|#{NAV_GLYPHS}\z/, "").sub(/:\s*\z/, "")
  end

  # text in parentheses is left out, unless that's all there is
  def slugify(text)
    text = text.downcase
    to_slug(text.gsub(/\s*\([^()]*\)/, "")).presence || to_slug(text)
  end

  def to_slug(text)
    text.gsub(/[^\p{Alnum}]+/, "-").delete_prefix("-").delete_suffix("-")
  end
end
