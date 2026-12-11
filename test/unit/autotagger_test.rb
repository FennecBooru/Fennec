# frozen_string_literal: true

require("test_helper")

class AutotaggerTest < ActiveSupport::TestCase
  context("Autotagger") do
    should("have a description for every automatic tag") do
      assert_equal(Autotagger::TAG_NAMES.sort, Autotagger::DESCRIPTIONS.keys.sort)
    end
  end
end
