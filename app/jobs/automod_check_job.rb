# frozen_string_literal: true

class AutomodCheckJob < ApplicationJob
  queue_as(:default)

  def perform(record, targets)
    AutomodRule.check!(record, targets)
  end
end
