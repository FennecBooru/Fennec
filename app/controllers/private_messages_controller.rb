# frozen_string_literal: true

class PrivateMessagesController < ApplicationController
  respond_to(:html, :json)
  before_action(:block_create_unless_allowed, only: :create)

  openapi("Search Private Messages", login: true) do
    param(:folder, :string, enum: %w[all sent received])
    search(PrivateMessage)
    returns([PrivateMessage])
    errors(403)
  end
  def index
    @query = authorize(PrivateMessage).html_includes(request, :from, :to)
                                      .for_folder(params[:folder], CurrentUser.user)
                                      .search_current(search_params(PrivateMessage))
    @private_messages = @query.paginate(params[:page], limit: params[:limit])
    respond_with(@private_messages)
  end

  openapi("Get Private Message", login: true) do
    param(:key, :string, "Allows seeing a message that wasn't sent to or by you.")
    returns(PrivateMessage)
    errors(403, 404)
  end
  def show
    if params[:key].present?
      @private_message = PrivateMessage.find_by!(id: params[:id], key: params[:key])
      authorize(PrivateMessage) # We can't check visible with Pundit due to the key
      raise(User::PrivilegeError) unless @private_message.visible_to?(CurrentUser.user, params[:key])
    else
      @private_message = authorize(PrivateMessage.find(params[:id]))
    end
    respond_with(@private_message) do |format|
      format.html { @private_message.mark_as_read!(CurrentUser.user) if @private_message.to_id == CurrentUser.user.id }
    end
  end

  def new
    if params[:respond_to_id].present?
      parent = authorize(PrivateMessage.find(params[:respond_to_id]), :respond?)
      @private_message = parent.build_response(forward: params[:forward])
    else
      @private_message = authorize(PrivateMessage.new_with_current(:from, permitted_attributes(PrivateMessage)))
    end

    respond_with(@private_message)
  end

  openapi("Create Private Message", "Using this with an API key has to be allowed for you by an admin. Either `to_id` or `to_name` is required.") do
    body(PrivateMessage, required: %i[title body]) { field(:to_name, :string) }
    returns(PrivateMessage, status: 201)
    errors(403, 422)
  end
  def create
    authorize(PrivateMessage.new_with_current(:from, permitted_attributes(PrivateMessage)))
    with_idempotency_token(PrivateMessage) do
      @private_message = PrivateMessage.create(**permitted_attributes(PrivateMessage), from: CurrentUser.user)
      @private_message.persisted?
    end
    respond_with(@private_message)
  end

  openapi("Delete Private Message") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @private_message = authorize(PrivateMessage.find(params[:id]))
    @private_message.mark_as_read!(CurrentUser.user) if @private_message.to_id == CurrentUser.user.id
    @private_message.soft_delete_for!(CurrentUser.user)
    respond_with(@private_message) do |format|
      format.html { redirect_to(private_messages_path, notice: "Message deleted") }
    end
  end

  openapi("Mark Private Message As Read") do
    returns(204)
    errors(403, 404)
  end
  def mark_as_read
    @private_message = authorize(PrivateMessage.find(params[:id]))
    @private_message.mark_as_read!(CurrentUser.user)
  end

  openapi("Mark Private Message As Unread") do
    returns(204)
    errors(403, 404)
  end
  def mark_as_unread
    @private_message = authorize(PrivateMessage.find(params[:id]))
    @private_message.mark_as_unread!(CurrentUser.user)
    respond_to do |format|
      format.html { redirect_to(private_messages_path, notice: "Message marked as unread") }
      format.json
    end
  end

  openapi("Mark All Private Messages As Read") do
    returns(204)
    errors(403)
  end
  def mark_all_as_read
    authorize(PrivateMessage)
    CurrentUser.user.received_private_messages.unread.where(is_deleted_by_recipient: false).find_each do |x|
      x.update_column(:is_read, true)
    end
    CurrentUser.user.update(unread_private_message_count: 0)
    respond_to do |format|
      format.html { redirect_to(private_messages_path, notice: "All messages marked as read") }
      format.json
    end
  end

  openapi("Mark Private Message As Spam", "You must be Moderator+.") do
    returns(204)
    errors(403, 404)
  end
  def mark_spam
    @private_message = authorize(PrivateMessage.find(params[:id]))
    @private_message.mark_spam!(CurrentUser.user)
    notice("#{PrivateMessages.singular} marked as spam")
    respond_with(@private_message)
  end

  openapi("Mark Private Message As Not Spam", "You must be Moderator+.") do
    returns(204)
    errors(403, 404)
  end
  def mark_not_spam
    @private_message = authorize(PrivateMessage.find(params[:id]))
    @private_message.mark_not_spam!(CurrentUser.user)
    notice("#{PrivateMessages.singular} marked as not spam")
    respond_with(@private_message)
  end

  private

  def block_create_unless_allowed
    return if CurrentUser.user.allow_private_message_api?
    block_apikey_authentication
  end
end
