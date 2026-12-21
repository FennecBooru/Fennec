# frozen_string_literal: true

require("test_helper")
require_relative("helper")

module Sources
  module Alternates
    class InkbunnyTest < ActiveSupport::TestCase
      extend(Helper)

      context("A normal source from Inkbunny") do
        alternate_should_work(
          "https://inkbunny.net/s/2082543",
          Sources::Alternates::Inkbunny,
          "https://inkbunny.net/s/2082543",
        )
      end

      context("A direct image source from Inkbunny") do
        alternate_should_work(
          "https://gb2.ib.metapix.net/files/full/3012/3012936_MeganBryar_meganbryar.png",
          Sources::Alternates::Inkbunny,
          "https://gb2.ib.metapix.net/files/full/3012/3012936_MeganBryar_meganbryar.png",
        )
      end

      context("An Inkbunny source with an anchor") do
        alternate_should_work(
          "https://inkbunny.net/s/2582678-p2-#pictop",
          Sources::Alternates::Inkbunny,
          "https://inkbunny.net/s/2582678-p2",
        )
      end

      context("An Inkbunny source with trailing dash") do
        alternate_should_work(
          "https://inkbunny.net/s/237847384-p3-",
          Sources::Alternates::Inkbunny,
          "https://inkbunny.net/s/237847384-p3",
        )
      end

      context("An Inkbunny submissionview.php source") do
        alternate_should_work(
          "https://inkbunny.net/submissionview.php?id=2582678",
          Sources::Alternates::Inkbunny,
          "https://inkbunny.net/s/2582678",
        )
      end

      context("An Inkbunny submissionview.php source with a page") do
        alternate_should_work(
          "https://inkbunny.net/submissionview.php?id=2582678&page=2",
          Sources::Alternates::Inkbunny,
          "https://inkbunny.net/s/2582678-p2",
        )
      end

      context("An Inkbunny submissionview.php source on the first page") do
        alternate_should_work(
          "https://inkbunny.net/submissionview.php?id=2582678&page=1",
          Sources::Alternates::Inkbunny,
          "https://inkbunny.net/s/2582678",
        )
      end
    end
  end
end
