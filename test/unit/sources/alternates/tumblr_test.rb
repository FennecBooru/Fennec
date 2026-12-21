# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module Sources
  module Alternates
    class TumblrTest < ActiveSupport::TestCase
      extend(Helper)

      context("A link with a source param") do
        alternate_should_work(
          "https://www.tumblr.com/unsafescapewolf/785066139893022720/raoul-in-boxers-kofi-underwear-doodles-2025?source=share",
          Sources::Alternates::Tumblr,
          "https://www.tumblr.com/unsafescapewolf/785066139893022720/raoul-in-boxers-kofi-underwear-doodles-2025",
        )
      end

      context("A link with source and redirect_to params") do
        alternate_should_work(
          "https://www.tumblr.com/drvoidiguana/819383429689950208/i-really-like-to-turn-characters-into-animals-as?redirect_to=%2Fdrvoidiguana%2F819383429689950208%2Fi-really-like-to-turn-characters-into-animals-as&source=blog_view_login_wall",
          Sources::Alternates::Tumblr,
          "https://www.tumblr.com/drvoidiguana/819383429689950208/i-really-like-to-turn-characters-into-animals-as",
        )
      end

      context("A link with an empty query") do
        alternate_should_work(
          "https://www.tumblr.com/unsafescapewolf/785066139893022720/raoul-in-boxers-kofi-underwear-doodles-2025?",
          Sources::Alternates::Tumblr,
          "https://www.tumblr.com/unsafescapewolf/785066139893022720/raoul-in-boxers-kofi-underwear-doodles-2025",
        )
      end

      context("A link with other params") do
        alternate_should_work(
          "http://www.tumblr.com/search/fennec?t=365",
          Sources::Alternates::Tumblr,
          "https://www.tumblr.com/search/fennec?t=365",
        )
      end
    end
  end
end
