# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module Sources
  module Alternates
    class TapasTest < ActiveSupport::TestCase
      extend(Helper)

      context("A mobile link") do
        alternate_should_work(
          "http://m.tapas.io/episode/189498",
          Sources::Alternates::Tapas,
          "https://tapas.io/episode/189498",
        )
      end

      context("A desktop link") do
        alternate_should_work(
          "https://tapas.io/episode/189498",
          Sources::Alternates::Tapas,
          "https://tapas.io/episode/189498",
        )
      end
    end
  end
end
