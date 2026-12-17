#!/usr/bin/env ruby
# frozen_string_literal: true

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))

requires_migration!("20261216183525", plugin: "comments")

return unless Fennec::Plugin.installed?("comments")

Comment.without_timeout do
  Comment.where("body_tsv IS NULL").in_batches(of: 10_000) do |batch|
    batch.update_all("body_tsv = to_tsvector('english'::regconfig, COALESCE(body, ''))")
  end
end
