# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module Sources
  module Alternates
    class WebtoonsTest < ActiveSupport::TestCase
      extend(Helper)

      context("A mobile link") do
        alternate_should_work(
          "https://m.webtoons.com/en/canvas/forestdale/forestdale-314-missed-birthday/viewer?title_no=856922&episode_no=314",
          Sources::Alternates::Webtoons,
          "https://www.webtoons.com/en/canvas/forestdale/forestdale-314-missed-birthday/viewer?title_no=856922&episode_no=314",
        )
      end

      context("A desktop link") do
        alternate_should_work(
          "http://www.webtoons.com/en/canvas/forestdale/forestdale-314-missed-birthday/viewer?title_no=856922&episode_no=314",
          Sources::Alternates::Webtoons,
          "https://www.webtoons.com/en/canvas/forestdale/forestdale-314-missed-birthday/viewer?title_no=856922&episode_no=314",
        )
      end
    end
  end
end
