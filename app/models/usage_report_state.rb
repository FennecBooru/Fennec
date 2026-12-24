# frozen_string_literal: true

class UsageReportState < ApplicationRecord
  attribute(:secret, default: -> { SecureRandom.hex(32) })

  def self.instance
    find_or_create_by!(id: 1)
  end

  def reset_instance!
    update!(secret: SecureRandom.hex(32), last_sent_at: nil)
  end
end
