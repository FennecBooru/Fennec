# frozen_string_literal: true

require("test_helper")

class SetDiffTest < ActiveSupport::TestCase
  context("SetDiff") do
    should("pair similar removals and additions as changes") do
      diff = SetDiff.new(%w[https://example.com/a new], %w[http://example.com/a old_thing], [])

      assert_equal([%w[http://example.com/a https://example.com/a]], diff.changed)
      assert_equal(%w[new], diff.added)
      assert_equal(%w[old_thing], diff.removed)
    end

    should("not compare strings that are too long") do
      long = "a" * 300
      diff = SetDiff.new(["#{long}b"], [long], [])

      assert_empty(diff.changed)
      assert_equal(["#{long}b"], diff.added)
      assert_equal([long], diff.removed)
    end

    should("stop comparing once the total budget is used") do
      removed = Array.new(60) { |i| "#{'x' * 200}#{i}" }
      added = Array.new(60) { |i| "#{'y' * 200}#{i}" }
      DidYouMean::Levenshtein.expects(:distance).at_most((SetDiff::MAX_TOTAL_CELLS / (201 * 201)) + 1).returns(1000)
      SetDiff.new(added, removed, [])
    end
  end
end
