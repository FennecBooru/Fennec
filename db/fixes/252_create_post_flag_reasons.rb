#!/usr/bin/env ruby
# frozen_string_literal: true

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))
require(Rails.root.join("db/seeds/post_flag_reasons"))

requires_migration!(20261213021328)

# the reasons that were previously hardcoded in the config
ModAction.without_logging { PostFlagReasons.run! }
