# frozen_string_literal: true

module Admin
  class AuditLogsController < ApplicationController
    respond_to(:html, :json)

    openapi("Search Staff Audit Logs", "You must be Moderator+.", login: true, tag: "Staff Audit Logs") do
      search(StaffAuditLog)
      returns([StaffAuditLog])
      errors(403)
    end
    def index
      @audit_logs = authorize(StaffAuditLog).html_includes(request, :user)
                                            .search_current(search_params(StaffAuditLog))
                                            .paginate(params[:page], limit: params[:limit])
      respond_with(@audit_logs)
    end
  end
end
