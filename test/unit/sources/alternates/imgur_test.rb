# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module Sources
  module Alternates
    class ImgurTest < ActiveSupport::TestCase
      extend(Helper)

      context("A gallery link") do
        alternate_should_work(
          "http://imgur.com/gallery/qFKojyz",
          Sources::Alternates::Imgur,
          "https://imgur.com/gallery/qFKojyz",
        )
      end

      context("A mobile link") do
        alternate_should_work(
          "https://m.imgur.com/a/zZkdMts",
          Sources::Alternates::Imgur,
          "https://imgur.com/a/zZkdMts",
        )
      end
    end
  end
end
