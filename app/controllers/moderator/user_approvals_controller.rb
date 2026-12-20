# frozen_string_literal: true

module Moderator
  class UserApprovalsController < ApplicationController
    openapi_skip(:index)

    respond_to(:html, :json)

    def index
      @user_approvals = authorize(UserApproval).html_includes(request, :user, :updater)
                                               .search_current(search_params(UserApproval))
                                               .paginate(params[:page], limit: params[:limit])
    end

    openapi("Approve User", "You must be Moderator+.", tag: "User Approvals") do
      returns(204)
      errors(403, 404)
    end
    def approve
      @user_approval = authorize(UserApproval.find(params[:id]))

      @user_approval.approve!(CurrentUser.user)
      if @user_approval.errors.empty?
        flash[:notice] = "User approved"
      else
        flash[:notice] = @user_approval.errors.full_messages.join("; ")
      end
      respond_with(@user_approval) do |fmt|
        fmt.html { redirect_back_or_to({ action: :index }) }
      end
    end

    openapi("Reject User", "You must be Moderator+.", tag: "User Approvals") do
      returns(204)
      errors(403, 404)
    end
    def reject
      @user_approval = authorize(UserApproval.find(params[:id]))
      @user_approval.reject!(CurrentUser.user)
      if @user_approval.errors.empty?
        flash[:notice] = "User rejected"
      else
        flash[:notice] = @user_approval.errors.full_messages.join("; ")
      end
      respond_with(@user_approval) do |fmt|
        fmt.html { redirect_back_or_to({ action: :index }) }
      end
    end
  end
end
