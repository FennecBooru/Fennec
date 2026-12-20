# frozen_string_literal: true

module Users
  class FeedbacksController < ApplicationController
    requires_feature(:user_feedback)
    respond_to(:html, :json)

    openapi("Search User Feedback", tag: "User Feedback") do
      search(UserFeedback) { field(:deleted, :string, "Defaults to excluded.", enum: %w[excluded included only]) }
      returns([UserFeedback])
    end
    def index
      @user_feedbacks = authorize(UserFeedback).html_includes(request, :user, :creator)
                                               .search_current(search_params(UserFeedback))
                                               .paginate(params[:page], limit: params[:limit])
      respond_with(@user_feedbacks)
    end

    openapi("Get User Feedback", tag: "User Feedback") do
      returns(UserFeedback)
      errors(404)
    end
    def show
      @user_feedback = authorize(UserFeedback.find(params[:id]))
      respond_with(@user_feedback)
    end

    def new
      @user_feedback = authorize(UserFeedback.new_with_current(:creator, permitted_attributes(UserFeedback)))
      respond_with(@user_feedback)
    end

    def edit
      @user_feedback = authorize(UserFeedback.find(params[:id]))
      respond_with(@user_feedback)
    end

    openapi("Create User Feedback", "You must be Moderator+. Either `user_id` or `user_name` is required.", tag: "User Feedback") do
      body(UserFeedback, required: %i[body category]) { field(:user_name, :string) }
      returns(UserFeedback, status: 201)
      errors(403, 422)
    end
    def create
      @user_feedback = authorize(UserFeedback.new_with_current(:creator, permitted_attributes(UserFeedback)))
      with_idempotency_token(UserFeedback) { @user_feedback.save }
      respond_with(@user_feedback)
    end

    openapi("Edit User Feedback", "You must be Moderator+.", tag: "User Feedback") do
      body(UserFeedback) { field(:send_update_notification, :boolean, "Only works if the body was changed.") }
      returns(204)
      errors(403, 404, 422)
    end
    def update
      @user_feedback = authorize(UserFeedback.find(params[:id]))
      params_update = permitted_attributes(@user_feedback)

      @user_feedback.update_with_current(:updater, params_update)
      not_changed = params_update[:send_update_private_message].to_s.truthy? && !@user_feedback.saved_change_to_body?
      notice("Not sending update, body not changed") if not_changed
      respond_with(@user_feedback)
    end

    openapi("Delete User Feedback", "You must be Moderator+.", tag: "User Feedback") do
      returns(204)
      errors(403, 404)
    end
    def delete
      @user_feedback = authorize(UserFeedback.find(params[:id]))
      @user_feedback.soft_delete_with_current(:updater)
      flash[:notice] = @user_feedback.errors.any? ? @user_feedback.errors.full_messages.join("; ") : "Feedback deleted"
      respond_with(@user_feedback) do |format|
        format.html { redirect_back_or_to(user_feedbacks_path(search: { user_id: @user_feedback.user_id })) }
      end
    end

    openapi("Undelete User Feedback", "You must be Moderator+.", tag: "User Feedback") do
      returns(204)
      errors(403, 404)
    end
    def undelete
      @user_feedback = authorize(UserFeedback.find(params[:id]))
      @user_feedback.soft_undelete_with_current(:updater)
      flash[:notice] = @user_feedback.errors.any? ? @user_feedback.errors.full_messages.join("; ") : "Feedback undeleted"
      respond_with(@user_feedback) do |format|
        format.html { redirect_back_or_to(user_feedbacks_path(search: { user_id: @user_feedback.user_id })) }
      end
    end

    openapi("Destroy User Feedback", "You must be Moderator+.", tag: "User Feedback") do
      returns(204)
      errors(403, 404)
    end
    def destroy
      @user_feedback = authorize(UserFeedback.find(params[:id]))
      @user_feedback.destroy_with_current(:destroyer)
      respond_with(@user_feedback) do |format|
        format.html { redirect_back_or_to(user_feedbacks_path) }
      end
    end
  end
end
