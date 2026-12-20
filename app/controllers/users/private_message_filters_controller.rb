# frozen_string_literal: true

module Users
  class PrivateMessageFiltersController < ApplicationController
    before_action(:load_private_message, except: %i[show])
    before_action(:load_private_message_filter)
    respond_to(:html, :json)

    openapi("Get Private Message Filter", login: true, tag: "Private Message Filter") do
      returns(PrivateMessageFilter)
      errors(403)
    end
    def show
      authorize(@private_message_filter)
      respond_with(@private_message_filter) do |format|
        format.html { redirect_to(edit_users_private_message_filter_path(private_message_id: params[:private_message_id])) }
      end
    end

    def edit
      authorize(@private_message, policy_class: PrivateMessageFilterPolicy)
    end

    openapi("Edit Private Message Filter", tag: "Private Message Filter") do
      body(PrivateMessageFilter)
      returns(204)
      errors(403, 422)
    end
    def update
      authorize(@private_message, policy_class: PrivateMessageFilterPolicy)
      @private_message_filter.update(permitted_attributes(@private_message_filter))
      respond_with(@private_message_filter) do |format|
        format.html do
          notice("Filter updated")
          return redirect_to(private_message_path(@private_message)) if @private_message
          redirect_to(private_messages_path)
        end
      end
    end

    private

    def load_private_message
      @private_message = PrivateMessage.find_by(id: params[:private_message_id])
    end

    def load_private_message_filter
      @private_message_filter = CurrentUser.private_message_filter || CurrentUser.build_private_message_filter
    end
  end
end
