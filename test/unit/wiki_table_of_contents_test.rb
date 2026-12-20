# frozen_string_literal: true

require("test_helper")

class WikiTableOfContentsTest < ActiveSupport::TestCase
  def contents(dtext)
    WikiTableOfContents.new(DTextHelper.format_text(dtext))
  end

  def outline(dtext)
    contents(dtext).entries.map { |entry| [entry.depth, entry.id, entry.text] }
  end

  context("The wiki table of contents") do
    should("be empty without headers or sections") do
      assert_equal([], outline("just text"))
      assert_equal([], outline(""))
    end

    should("nest headers relative to each other") do
      assert_equal([[0, "dtext-a", "A"], [1, "dtext-b", "B"], [0, "dtext-c", "C"]], outline("h4. A\n\nh6. B\n\nh4. C"))
    end

    should("nest sections") do
      dtext = "h2. A\n\n[section=B]\nh1. C\n\n[section=D]\ntext\n[/section]\n[/section]\n\nh3. E"

      assert_equal([[0, "dtext-a", "A"], [1, "dtext-b", "B"], [2, "dtext-c", "C"], [3, "dtext-d", "D"], [1, "dtext-e", "E"]], outline(dtext))
    end

    should("only list a header and section with the same name once") do
      assert_equal([[0, "dtext-a", "A"], [1, "dtext-b", "B"]], outline("h2. A\n\n[section=A]\nh3. B\n[/section]"))
    end

    should("skip sections without a title") do
      assert_equal([[0, "dtext-a", "A"]], outline("[section]\nh2. A\n[/section]"))
    end

    should("keep existing ids") do
      assert_equal([[0, "dtext-b-1", "B"], [0, "dtext-b", "A"], [0, "c", "D"]], outline("h2. B\n\nh2#b. A\n\nh2. D [#c]"))
    end

    should("number repeated names") do
      assert_equal(%w[dtext-a dtext-a-1 dtext-a-2], contents("h2. A\n\nh2. A\n\nh2. A").entries.map(&:id))
    end

    should("clean up names") do
      assert_equal([[0, "dtext-a-b", "A & B"]], outline(%(h2. "▲":#top [b]A[/b] & B:)))
      assert_equal([[0, "dtext-a", "A (b)"]], outline("h2. A (b)"))
      assert_equal([[0, "dtext-b", "(b)"]], outline("h2. (b)"))
    end

    should("only change the html to add ids") do
      dtext = "h2. A & \"B\"\n\n[section,expanded=C <b>]\n* d\n[/section]\n\n[code]<h2>e</h2>[/code]"
      html = contents(dtext).html

      assert_predicate(html, :html_safe?)
      assert_includes(html, %(<h2 id="dtext-a-b">))
      assert_includes(html, %(<summary id="dtext-c-b">))
      assert_equal(DTextHelper.format_text(dtext), html.gsub(/ id="[^"]*"/, ""))
    end
  end
end
