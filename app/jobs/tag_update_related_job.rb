# frozen_string_literal: true

class TagUpdateRelatedJob < ApplicationJob
  queue_as(:tags)

  def perform(tag_id)
    # the tag may have been destroyed while it was queued
    Tag.find_by(id: tag_id)&.update_related
  end
end
