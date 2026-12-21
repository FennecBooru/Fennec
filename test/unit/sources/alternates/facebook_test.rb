# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module Sources
  module Alternates
    class FacebookTest < ActiveSupport::TestCase
      extend(Helper)

      context("A mobile link") do
        alternate_should_work(
          "https://m.facebook.com/photo.php?fbid=3058563794264742&id=896121230509020&set=a.291602508185194&source=43",
          Sources::Alternates::Facebook,
          "https://www.facebook.com/photo.php?fbid=3058563794264742",
        )
      end

      context("A web. link") do
        alternate_should_work(
          "http://web.facebook.com/photo.php?fbid=3058563794264742",
          Sources::Alternates::Facebook,
          "https://www.facebook.com/photo.php?fbid=3058563794264742",
        )
      end

      context("A /photo link") do
        alternate_should_work(
          "https://www.facebook.com/photo?fbid=3058563794264742&set=a.291602508185194&source=43",
          Sources::Alternates::Facebook,
          "https://www.facebook.com/photo.php?fbid=3058563794264742",
        )
      end

      context("A /photo/ link") do
        alternate_should_work(
          "https://www.facebook.com/photo/?fbid=3058563794264742&set=a.291602508185194",
          Sources::Alternates::Facebook,
          "https://www.facebook.com/photo.php?fbid=3058563794264742",
        )
      end

      context("A photo.php link without an fbid") do
        alternate_should_work(
          "https://www.facebook.com/photo.php?set=a.291602508185194",
          Sources::Alternates::Facebook,
          "https://www.facebook.com/photo.php?set=a.291602508185194",
        )
      end

      context("A story.php link with tracking") do
        alternate_should_work(
          "https://m.facebook.com/story.php?story_fbid=pfbid021Xh5bfEy1wjHgqKCcNpyn5f6pfFyp3wNW6ziaPUrP999cLUanJgnf95XfuwLCAGAl&id=100070332554180&mibextid=NOb6eG&_rdr",
          Sources::Alternates::Facebook,
          "https://www.facebook.com/story.php?id=100070332554180&story_fbid=pfbid021Xh5bfEy1wjHgqKCcNpyn5f6pfFyp3wNW6ziaPUrP999cLUanJgnf95XfuwLCAGAl",
        )
      end

      context("A profile link") do
        alternate_should_work(
          "https://www.facebook.com/someartist",
          Sources::Alternates::Facebook,
          "https://www.facebook.com/someartist",
        )
      end
    end
  end
end
