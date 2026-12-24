# frozen_string_literal: true

module Admin
  class UsageReportsController < ApplicationController
    before_action { authorize(:usage_report) }
    openapi_skip(:show, :dismiss, :reset, :send_now, :destroy)

    def show
      @state = UsageReportState.instance
      @payload = UsageReport.payload
    end

    def dismiss
      UsageReportState.instance.update!(notice_dismissed_at: Time.now)
      redirect_back_or_to(admin_usage_report_path)
    end

    def reset
      return redirect_to(admin_usage_report_path, notice: "The install ID can't be reset from here") unless UsageReport.resettable?
      UsageReportState.instance.reset_instance!
      redirect_to(admin_usage_report_path, notice: "Install ID reset")
    end

    def send_now
      return redirect_to(admin_usage_report_path, notice: "Reports can't be sent from here") unless UsageReport.sendable?
      UsageReport.send!
      redirect_to(admin_usage_report_path, notice: "Report sent")
    rescue Faraday::Error => e
      redirect_to(admin_usage_report_path, notice: "Failed to send the report: #{e.message}")
    end

    def destroy
      return redirect_to(admin_usage_report_path, notice: "The sent reports can't be deleted from here") unless UsageReport.deletable?
      UsageReport.delete!
      redirect_to(admin_usage_report_path, notice: "Sent reports deleted")
    rescue Faraday::Error
      redirect_to(admin_usage_report_path, notice: "Failed to delete the sent reports, try again later")
    end
  end
end
