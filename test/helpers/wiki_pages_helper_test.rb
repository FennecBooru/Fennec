# frozen_string_literal: true

require("test_helper")

class WikiPagesHelperTest < ActionView::TestCase
  include(ApplicationHelper)
  include(DeferredPosts)

  def render_wiki(body, **)
    Nokogiri::HTML.fragment(format_wiki_text(body, **).to_s)
  end

  context("format_wiki_text") do
    setup do
      @chart = create(:wiki_page, title: "size_chart", body: "h2. Examples\n\nChart content")
    end

    should("wrap the text like format_text") do
      assert_equal("hello", render_wiki("hello").at_css("div.styled-dtext p").text)
    end

    should("expand an include on its own line") do
      doc = render_wiki("Intro\n\n[include=size_chart]\n\nOutro")
      include = doc.at_css(".dtext-include[data-include='size_chart']")

      assert_includes(include.text, "Chart content")
      assert_equal(wiki_page_path(@chart), include.at_css(".dtext-include-source a")["href"])
      assert_not_includes(doc.text, "[include=")
    end

    should("expand an include in a section") do
      doc = render_wiki("[section=Examples]\n[include=size_chart]\n[/section]")

      assert_includes(doc.at_css("details .dtext-include").text, "Chart content")
    end

    should("normalize the title") do
      assert_includes(render_wiki("[include=Size Chart]").at_css(".dtext-include").text, "Chart content")
    end

    should("not expand includes in code blocks") do
      doc = render_wiki("[code]\n[include=size_chart]\n[/code]")

      assert_nil(doc.at_css(".dtext-include"))
      assert_includes(doc.at_css("pre").text, "[include=size_chart]")
    end

    should("not expand inline includes") do
      assert_nil(render_wiki("See [include=size_chart] here").at_css(".dtext-include"))
    end

    should("show missing pages") do
      missing = render_wiki("[include=no_such_page]").at_css(".dtext-include-missing")

      assert_includes(missing.text, "Missing wiki page")
      assert_includes(missing.at_css("a")["href"], "show_or_new")
    end

    should("not follow redirects") do
      create(:wiki_page, title: "redirect_chart", body: "Redirect body", parent: "size_chart")

      assert_not_nil(render_wiki("[include=redirect_chart]").at_css(".dtext-include-missing"))
    end

    should("only expand one level deep") do
      create(:wiki_page, title: "outer_chart", body: "Outer\n\n[include=size_chart]")
      doc = render_wiki("[include=outer_chart]")
      outer = doc.at_css(".dtext-include[data-include='outer_chart']")

      assert_includes(outer.text, "Outer")
      assert_includes(outer.at_css(".dtext-include-link").text, "size chart")
      assert_not_includes(doc.text, "Chart content")
    end

    should("not include the page in itself") do
      doc = render_wiki("[include=size_chart]", title: "size_chart")

      assert_not_nil(doc.at_css(".dtext-include-link"))
      assert_not_includes(doc.text, "Chart content")
    end

    should("show links when not expanding") do
      doc = render_wiki("[include=size_chart]", expand_includes: false)

      assert_not_nil(doc.at_css(".dtext-include-link"))
      assert_not_includes(doc.text, "Chart content")
    end

    should("limit how many pages are included") do
      titles = (1..(WikiPagesHelper::MAX_WIKI_INCLUDES + 1)).map { |n| create(:wiki_page, title: "chart_#{n}", body: "Body #{n}").title }
      doc = render_wiki(titles.map { |title| "[include=#{title}]" }.join("\n\n"))

      assert_equal(WikiPagesHelper::MAX_WIKI_INCLUDES, doc.css(".dtext-include[data-include]").size)
      assert_equal(1, doc.css(".dtext-include-link").size)
    end

    should("escape the included title") do
      assert_nil(render_wiki("[include=<script>alert(1)</script>]").at_css("script"))
    end

    should("share the thumbnail limit with included pages") do
      create(:wiki_page, title: "thumb_chart", body: "thumb #2\n\nthumb #3")
      html = format_wiki_text("thumb #1\n\n[include=thumb_chart]", max_thumbs: 2).to_s

      assert_equal(2, html.scan("thumb-placeholder-link").size)
    end
  end
end
