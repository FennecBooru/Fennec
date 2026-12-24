#!/usr/bin/env ruby
# frozen_string_literal: true

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))
require(Rails.root.join("db/seeds/post_flag_reasons"))

# the models need the newest columns
requires_migration!("20261224120702")

# this was 252 before, don't bring back reasons that were deleted since
return if PostFlagReason.exists?

# the reasons that were previously hardcoded in the config
ModAction.without_logging { PostFlagReasons.run! }
