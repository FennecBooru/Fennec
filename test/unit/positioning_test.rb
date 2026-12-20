# frozen_string_literal: true

require("test_helper")

class PositioningTest < ActiveSupport::TestCase
  Item = Struct.new(:name, :after, :before)

  def assert_order(expected, *items)
    assert_equal(expected, Positioning.sort(items.map { |item| Item.new(*item) }, &:name).map(&:name))
  end

  should("keep the order of items without a position") do
    assert_order(%w[a b c], %w[a], %w[b], %w[c])
  end

  should("put items next to others, wherever they were added") do
    assert_order(%w[a x b], %w[a], %w[b], %w[x a])
    assert_order(%w[a x b], %w[x a], %w[a], %w[b])
    assert_order(%w[a x b], %w[a], %w[b], ["x", nil, "b"])
    assert_order(%w[a x y b], %w[a], %w[b], %w[x a], %w[y a])
    assert_order(%w[a x y b], %w[a], %w[b], ["x", nil, "b"], ["y", nil, "b"])
  end

  should("use the first one that exists") do
    assert_order(%w[a x b], %w[a], %w[b], ["x", %w[missing a b]])
    assert_order(%w[a b y x], %w[a], %w[b], ["x", %w[y a]], %w[y b])
    assert_order(%w[a b x], %w[a], %w[b], ["x", %w[missing]])
    assert_order(%w[a x b], %w[a], %w[b], %w[x missing b])
  end

  should("support symbols and the same name being used again") do
    items = [Item.new(:a), Item.new(:b), Item.new(:x, "a"), Item.new(:b)]

    assert_equal(%i[a x b b], Positioning.sort(items, &:name).map(&:name))
  end

  should("not allow items to be around each other") do
    error = assert_raises(ArgumentError) { assert_order([], %w[a], %w[x y], %w[y x]) }

    assert_match(/x, y/, error.message)
  end

  # otherwise typos would only put them at the end
  should("have a position that exists for everything positioned") do
    lists = SiteMap.sections.to_h { |section| ["the #{section.title} section", [section.links, :label]] }
    lists["the site map"] = [SiteMap.sections, :title]
    AdminConfig::Fields.all_fields.group_by(&:category).each { |category, fields| lists["the #{category} options"] = [fields, :attribute] }
    unknown = lists.flat_map do |list, (items, name)|
      names = items.map { |item| item.public_send(name).to_s }
      items.flat_map { |item| [*item.try(:after), *item.try(:before)].map(&:to_s) - names }.map { |missing| "#{missing} isn't in #{list}" }
    end

    assert_empty(unknown)
  end
end
