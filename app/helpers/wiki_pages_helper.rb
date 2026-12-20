# frozen_string_literal: true

module WikiPagesHelper
  def link_to_wiki_or_new(text, tag = text, **)
    return link_to(text, posts_path(tags: tag), **) unless Feature.enabled?(:wiki)
    link_to(text, show_or_new_wiki_pages_path(title: tag), **)
  end

  def multiple_link_to_wiki_or_new(tags)
    safe_join(tags.map { |tag| link_to_wiki_or_new(tag) }, ", ")
  end

  def wiki_page_automated_tag_notice(wiki_page)
    description = Autotagger::DESCRIPTIONS[wiki_page.title]
    return if description.blank? || !AdminConfig.instance.enable_autotagging?
    render("wiki_pages/automated_tag_notice", description: description)
  end

  def wiki_page_alias_and_implication_list(wiki_page)
    render("tags/alias_and_implication_list", tag: wiki_page.tag || Tag.new(name: wiki_page.title))
  end

  def wiki_page_featured_post_links(version)
    return "none" if version.featured_posts.empty?
    safe_join(version.featured_posts.map { |id| link_to("##{id}", post_path(id)) }, " ")
  end

  def wiki_page_post_previews(wiki_page)
    tag.div(id: "wiki-page-posts") do
      if Post.system_count(wiki_page.title) > 0
        header = tag.h2(safe_join(["Posts (", link_to("view all", posts_path(tags: wiki_page.title)), ")"]))
        header + wiki_page.post_set(CurrentUser.user).presenter.post_previews_html(self)
      end
    end
  end

  delegate(:safe_wiki, to: :WikiPage)

  # an [include=title] on its own line is a paragraph with nothing else in it
  WIKI_INCLUDE_HTML = %r{<p>\[include=([^\]<]+?)\]</p>}i
  MAX_WIKI_INCLUDES = 5

  # Formats a wiki body with each [include=title] line replaced by that page's body.
  # Only one level deep, includes in an included page are shown as links
  def format_wiki_text(body, title: nil, expand_includes: true, max_thumbs: 75)
    html, post_ids = parse_dtext(body, allow_color: true, max_thumbs: max_thumbs)
    html = expand_wiki_includes(html, host: title, expand: expand_includes, thumb_budget: max_thumbs - post_ids.size)
    tag.div(raw(html), class: "styled-dtext") # rubocop:disable Rails/OutputSafety
  end

  private

  def expand_wiki_includes(html, host:, expand:, thumb_budget:)
    titles = html.scan(WIKI_INCLUDE_HTML).map { |(title)| wiki_include_title(title) }.uniq
    return html if titles.empty?

    expanded = expand ? (titles - [host]).first(MAX_WIKI_INCLUDES) : []
    pages = expanded.empty? ? {} : WikiPage.where(title: expanded).index_by(&:title)

    html.gsub(WIKI_INCLUDE_HTML) do
      target = wiki_include_title(Regexp.last_match(1))
      page = pages[target]

      if expanded.exclude?(target)
        wiki_include_box("dtext-include-link", "Includes: ", target)
      elsif page.nil? || page.parent.present? || page.body.blank?
        wiki_include_box("dtext-include-missing", "Missing wiki page: ", target)
      else
        inner, ids = parse_dtext(page.body, allow_color: true, max_thumbs: [thumb_budget, 0].max)
        thumb_budget -= ids.size
        inner = expand_wiki_includes(inner, host: nil, expand: false, thumb_budget: 0)
        source = tag.div(safe_join(["Included from ", link_to(page.pretty_title, wiki_page_path(page))]), class: "dtext-include-source")
        tag.div(source + raw(inner), class: "dtext-include", data: { include: page.title }).to_s # rubocop:disable Rails/OutputSafety
      end
    end
  end

  def wiki_include_title(title)
    WikiPage.normalize_title(CGI.unescapeHTML(title).strip)
  end

  def wiki_include_box(css_class, label, target)
    tag.div(safe_join([label, link_to(target.tr("_", " "), show_or_new_wiki_pages_path(title: target))]), class: "dtext-include #{css_class}").to_s
  end
end
