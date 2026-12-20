# frozen_string_literal: true

# Puts items of a list next to other ones, for lists plugins can add to. after: and before: are the names of other items, the
# first one that's in the list is used, so plugins can name things that might not be there. Items are put at the end if none of
# them are. This is done when the list is used, so it doesn't matter which plugin is loaded first.
module Positioning
  module_function

  # the block returns the name of an item
  def sort(items, &name)
    named = items.reverse.index_by { |item| name.call(item).to_s }
    roots = []
    followers = { after: {}, before: {} }.transform_values(&:compare_by_identity)
    items.each do |item|
      side, other = anchor(item, named)
      side ? (followers[side][other] ||= []) << item : roots << item
    end

    sorted = roots.flat_map { |item| with_followers(item, followers) }
    return sorted if sorted.size == items.size
    missing = items.reject { |item| sorted.any? { |other| other.equal?(item) } }
    raise(ArgumentError, "These are positioned around each other: #{missing.map(&name).join(', ')}")
  end

  # after: is used over before:
  def anchor(item, named)
    %i[after before].each do |side|
      other = Array(item.try(side)).filter_map { |key| named[key.to_s] }.find { |found| !found.equal?(item) }
      return [side, other] if other
    end
    nil
  end

  def with_followers(item, followers)
    before, after = %i[before after].map { |side| followers[side].fetch(item, []).flat_map { |other| with_followers(other, followers) } }
    [*before, item, *after]
  end
end
