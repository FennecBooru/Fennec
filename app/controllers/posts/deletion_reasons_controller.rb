# frozen_string_literal: true

module Posts
  class DeletionReasonsController < ApplicationController
    before_action(:load_reason, only: %i[edit update destroy])
    respond_to(:html, :json)

    openapi("List Post Deletion Reasons", "You must be able to approve posts.", login: true) do
      returns([PostDeletionReason])
      errors(403)
    end
    def index
      @reasons = authorize(PostDeletionReason).html_includes(request, :creator)
                                              .order(order: :asc)
      respond_with(@reasons)
    end

    def new
      @reason = authorize(PostDeletionReason.new_with_current(:creator))
    end

    def edit
      authorize(PostDeletionReason)
    end

    openapi("Create Post Deletion Reason", "You must be able to approve posts, and be Admin+.") do
      body(PostDeletionReason, required: %i[reason]) do
        field(:reason, :string, "Can have %PARENT_ID% and %OTHER_ID% as placeholders.")
        field(:title, :string, "The title in the quick mod menu. Needs a prompt.")
        field(:prompt, :string, "The text of the confirmation in the quick mod menu. Needs a title.")
      end
      returns(PostDeletionReason, status: 201)
      errors(403, 422)
    end
    def create
      @reason = authorize(PostDeletionReason.new_with_current(:creator, permitted_attributes(PostDeletionReason)))
      @reason.save
      flash[:notice] = @reason.valid? ? "Post deletion reason created" : @reason.errors.full_messages.join("; ")
      respond_with(@reason) do |fmt|
        fmt.html { redirect_to(post_deletion_reasons_path) }
      end
    end

    openapi("Edit Post Deletion Reason", "You must be able to approve posts, and be Admin+.") do
      body(PostDeletionReason) do
        field(:reason, :string, "Can have %PARENT_ID% and %OTHER_ID% as placeholders.")
        field(:title, :string, "The title in the quick mod menu. Needs a prompt.")
        field(:prompt, :string, "The text of the confirmation in the quick mod menu. Needs a title.")
      end
      returns(204)
      errors(403, 404, 422)
    end
    def update
      authorize(@reason)
      @reason.update_with_current(:updater, permitted_attributes(@reason))
      flash[:notice] = @reason.valid? ? "Post deletion reason updated" : @reason.errors.full_messages.join("; ")
      respond_with(@reason) do |fmt|
        fmt.html { redirect_to(post_deletion_reasons_path) }
      end
    end

    openapi("Delete Post Deletion Reason", "You must be able to approve posts, and be Admin+.") do
      returns(204)
      errors(403, 404)
    end
    def destroy
      authorize(@reason)
      @reason.destroy_with_current(:destroyer)
      flash[:notice] = "Post deletion reason deleted"
      respond_with(@reason) do |format|
        format.html { redirect_to(post_deletion_reasons_path) }
      end
    end

    openapi("Reorder Post Deletion Reasons", "You must be able to approve posts, and be Admin+. Every reason has to be included once.") do
      body([:object]) do
        field(:id, :integer)
        field(:order, :integer)
      end
      returns(204)
      errors(400, 403)
    end
    def reorder
      authorize(PostDeletionReason)
      new_orders = Array(params[:_json]).reject { |o| o[:id].nil? }
      new_ids = new_orders.pluck(:id)
      current_ids = PostDeletionReason.pluck(:id)
      missing = current_ids - new_ids
      extra = new_ids - current_ids
      duplicate = new_ids.select { |id| new_ids.count(id) > 1 }.uniq
      orders = new_orders.to_h { |o| [o[:id], o[:order].to_i] }
      duplicate_orders = orders.values.select { |order| orders.values.count(order) > 1 }.uniq

      return render_expected_error(400, "Missing ids: #{missing.join(', ')}") if missing.any?
      return render_expected_error(400, "Extra ids provided: #{extra.join(', ')}") if extra.any?
      return render_expected_error(400, "Duplicate ids provided: #{duplicate.join(', ')}") if duplicate.any?
      return render_expected_error(400, "Duplicate orders provided: #{duplicate_orders.join(', ')}") if duplicate_orders.any?

      changes = PostDeletionReason.apply_order!(orders)
      PostDeletionReason.log_reorder(changes, CurrentUser.user) if changes != 0

      respond_to do |format|
        format.html { redirect_back_or_to(post_deletion_reasons_path) }
        format.json { head(:no_content) }
      end
    end

    private

    def load_reason
      @reason = PostDeletionReason.find(params[:id])
    end
  end
end
