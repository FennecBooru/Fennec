# frozen_string_literal: true

module Posts
  module Replacements
    class RejectionReasonsController < ApplicationController
      requires_feature(:post_replacements)
      before_action(:load_reason, only: %i[edit update destroy])
      respond_to(:html, :json)

      openapi("List Post Replacement Rejection Reasons") do
        returns([PostReplacementRejectionReason])
        errors(403)
      end
      def index
        @reasons = authorize(PostReplacementRejectionReason).html_includes(request, :creator)
                                                            .order(order: :asc)
        respond_with(@reasons)
      end

      def new
        @reason = authorize(PostReplacementRejectionReason.new_with_current(:creator))
      end

      def edit
        authorize(PostReplacementRejectionReason)
      end

      openapi("Create Post Replacement Rejection Reason", "You must be able to approve posts, and be Admin+.") do
        body(PostReplacementRejectionReason, required: %i[reason])
        returns(PostReplacementRejectionReason, status: 201)
        errors(403, 422)
      end
      def create
        @reason = authorize(PostReplacementRejectionReason.new_with_current(:creator, permitted_attributes(PostReplacementRejectionReason)))
        @reason.save
        flash[:notice] = @reason.valid? ? "Post replacement rejection reason created" : @reason.errors.full_messages.join("; ")
        respond_with(@reason) do |fmt|
          fmt.html { redirect_to(post_replacement_rejection_reasons_path) }
        end
      end

      openapi("Edit Post Replacement Rejection Reason", "You must be able to approve posts, and be Admin+.") do
        body(PostReplacementRejectionReason)
        returns(204)
        errors(403, 404, 422)
      end
      def update
        authorize(@reason)
        @reason.update_with_current(:updater, permitted_attributes(@reason))
        flash[:notice] = @reason.valid? ? "Post replacement rejection reason updated" : @reason.errors.full_messages.join("; ")
        respond_with(@reason) do |fmt|
          fmt.html { redirect_to(post_replacement_rejection_reasons_path) }
        end
      end

      openapi("Delete Post Replacement Rejection Reason", "You must be able to approve posts, and be Admin+.") do
        returns(204)
        errors(403, 404)
      end
      def destroy
        authorize(@reason)
        @reason.destroy_with_current(:destroyer)
        flash[:notice] = "Post replacement rejection reason deleted"
        respond_with(@reason) do |format|
          format.html { redirect_to(post_replacement_rejection_reasons_path) }
        end
      end

      openapi("Reorder Post Replacement Rejection Reasons", "You must be able to approve posts, and be Admin+. Every reason has to be included once.") do
        body([:object]) do
          field(:id, :integer)
          field(:order, :integer)
        end
        returns(204)
        errors(400, 403)
      end
      def reorder
        authorize(PostReplacementRejectionReason)
        new_orders = Array(params[:_json]).reject { |o| o[:id].nil? }
        new_ids = new_orders.pluck(:id)
        current_ids = PostReplacementRejectionReason.pluck(:id)
        missing = current_ids - new_ids
        extra = new_ids - current_ids
        duplicate = new_ids.select { |id| new_ids.count(id) > 1 }.uniq
        orders = new_orders.to_h { |o| [o[:id], o[:order].to_i] }
        duplicate_orders = orders.values.select { |order| orders.values.count(order) > 1 }.uniq

        return render_expected_error(400, "Missing ids: #{missing.join(', ')}") if missing.any?
        return render_expected_error(400, "Extra ids provided: #{extra.join(', ')}") if extra.any?
        return render_expected_error(400, "Duplicate ids provided: #{duplicate.join(', ')}") if duplicate.any?
        return render_expected_error(400, "Duplicate orders provided: #{duplicate_orders.join(', ')}") if duplicate_orders.any?

        changes = PostReplacementRejectionReason.apply_order!(orders)
        PostReplacementRejectionReason.log_reorder(changes, CurrentUser.user) if changes != 0

        respond_to do |format|
          format.html { redirect_back_or_to(post_replacement_rejection_reasons_path) }
          format.json { head(:no_content) }
        end
      end

      private

      def load_reason
        @reason = PostReplacementRejectionReason.find(params[:id])
      end
    end
  end
end
