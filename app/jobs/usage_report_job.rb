# frozen_string_literal: true

class UsageReportJob < ApplicationJob
  queue_as(:low)
  good_job_control_concurrency_with(total_limit: 1, key: -> { "UsageReportJob" })

  def perform
    UsageReport.send!
  rescue Faraday::Error => e
    # there's another one tomorrow
    Rails.logger.info("UsageReport: failed to send: #{e.message}")
  end
end
