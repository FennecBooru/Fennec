# frozen_string_literal: true

module Users
  class BlocksController < ApplicationController
    before_action(:load_user)
    respond_to(:html, :json)

    openapi("List User Blocks", "You must be the user or Admin+.", login: true) do
      paginated
      returns([UserBlock])
      errors(403, 404)
    end
    def index
      authorize(@user, policy_class: UserBlockPolicy)
      @blocks = UserBlock.html_includes(request, :target)
                         .where(user_id: params[:user_id])
                         .paginate(params[:page], limit: params[:limit])
      respond_with(@blocks)
    end

    def new
      authorize(@user, policy_class: UserBlockPolicy)
      @block = UserBlock.new_with_current(:user, permitted_attributes(UserBlock))
    end

    def edit
      authorize(@user, policy_class: UserBlockPolicy)
      @block = @user.blocks.find(params[:id])
    end

    openapi("Create User Block", "You must be the user. Either `target_id` or `target_name` is required.") do
      body(UserBlock) { field(:target_name, :string) }
      returns(UserBlock, status: 201)
      errors(403, 404, 422)
    end
    def create
      authorize(@user, policy_class: UserBlockPolicy)
      @block = @user.blocks.create_with_current(:user, permitted_attributes(UserBlock))
      respond_with(@block, location: user_blocks_path(@user)) do |format|
        format.html do
          flash[:notice] = @block.errors.any? ? "Failed to block user: #{@block.errors.full_messages.join('; ')}" : "Successfully blocked @#{@block.target_name}"
          redirect_to(user_blocks_path(@user))
        end
      end
    end

    openapi("Edit User Block", "You must be the user.") do
      body(UserBlock)
      returns(204)
      errors(403, 404, 422)
    end
    def update
      authorize(@user, policy_class: UserBlockPolicy)
      @block = @user.blocks.find(params[:id])
      @block.update_with_current(:updater, permitted_attributes(@block))
      respond_with(@block, location: user_blocks_path(@user)) do |format|
        format.html do
          flash[:notice] = @block.errors.any? ? "Failed to update block: #{@block.errors.full_messages.join('; ')}" : "Block for @#{@block.target_name} updated"
          redirect_to(user_blocks_path(@user))
        end
      end
    end

    openapi("Delete User Block", "You must be the user.") do
      returns(204)
      errors(403, 404)
    end
    def destroy
      authorize(@user, policy_class: UserBlockPolicy)
      @block = @user.blocks.find(params[:id])
      @block.destroy_with_current(:destroyer)
      respond_with(@block) do |format|
        format.html do
          flash[:notice] = "Unblocked @#{@block.target_name}"
          redirect_to(user_blocks_path(@user))
        end
      end
    end

    def load_user
      if params[:user_id] == "current" && !CurrentUser.user.is_anonymous?
        redirect_to(user_blocks_path(CurrentUser.user))
      else
        @user = User.find(params[:user_id])
      end
    end
  end
end
