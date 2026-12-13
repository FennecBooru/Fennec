# frozen_string_literal: true

class BulkUpdateRequestsController < ApplicationController
  requires_feature(:tag_change_requests, only: %i[new create])
  respond_to(:html, :json)
  before_action(:load_bulk_update_request, except: %i[new create index])
  before_action(:ensure_lockdown_disabled, except: %i[index show])

  def index
    @bulk_update_requests = authorize(BulkUpdateRequest).html_includes(request, :forum_post, :creator, :approver)
                                                        .search_current(search_params(BulkUpdateRequest))
                                                        .paginate(params[:page], limit: params[:limit])
    respond_with(@bulk_update_requests)
  end

  def show
    @bulk_update_request = authorize(BulkUpdateRequest.find(params[:id]))
    respond_with(@bulk_update_request)
  end

  def new
    @bulk_update_request = authorize(BulkUpdateRequest.new_with_current(:creator))
    respond_with(@bulk_update_request)
  end

  def edit
    authorize(@bulk_update_request)
  end

  def create
    @bulk_update_request = authorize(BulkUpdateRequest.new_with_current(:creator, permitted_attributes(BulkUpdateRequest)))
    with_idempotency_token(BulkUpdateRequest) { @bulk_update_request.save }
    respond_with(@bulk_update_request)
  end

  def update
    authorize(@bulk_update_request)
    @bulk_update_request.should_validate = true
    @bulk_update_request.update_with_current(:updater, permitted_attributes(@bulk_update_request))
    notice("Bulk update request updated")
    respond_with(@bulk_update_request)
  end

  def approve
    authorize(@bulk_update_request).approve!(CurrentUser.user)
    notice(@bulk_update_request.valid? ? "Bulk update approved" : @bulk_update_request.errors.full_messages.join("; "))
    respond_with(@bulk_update_request)
  end

  def destroy
    authorize(@bulk_update_request).reject!(CurrentUser.user)
    notice("Bulk update request rejected")
    respond_with(@bulk_update_request, location: bulk_update_requests_path)
  end

  def revert
    authorize(@bulk_update_request)
    @version = @bulk_update_request.versions.find(params[:version_id])
    @bulk_update_request.revert_to!(@version, CurrentUser.user)
    notice("Bulk update request reverted")
    respond_with(@bulk_update_request, &:js)
  end

  private

  def load_bulk_update_request
    @bulk_update_request = BulkUpdateRequest.find(params[:id])
  end

  def ensure_lockdown_disabled
    access_denied if Security::Lockdown.aiburs_disabled? && !CurrentUser.user.is_staff?
  end
end
