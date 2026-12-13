# frozen_string_literal: true

module Posts
  class FlagReasonsController < ApplicationController
    before_action(:load_reason, only: %i[edit update destroy])
    respond_to(:html, :json)

    def index
      @reasons = authorize(PostFlagReason).html_includes(request, :updater)
                                          .order(order: :asc)
      respond_with(@reasons)
    end

    def new
      @reason = authorize(PostFlagReason.new_with_current(:creator))
    end

    def edit
      authorize(@reason)
    end

    def create
      @reason = authorize(PostFlagReason.new_with_current(:creator, permitted_attributes(PostFlagReason)))
      @reason.save
      flash[:notice] = @reason.valid? ? "Post flag reason created" : @reason.errors.full_messages.join("; ")
      respond_with(@reason) do |fmt|
        fmt.html { redirect_to(post_flag_reasons_path) }
      end
    end

    def update
      authorize(@reason)
      @reason.update_with_current(:updater, permitted_attributes(@reason))
      flash[:notice] = @reason.valid? ? "Post flag reason updated" : @reason.errors.full_messages.join("; ")
      respond_with(@reason) do |fmt|
        fmt.html { redirect_to(post_flag_reasons_path) }
      end
    end

    def destroy
      authorize(@reason)
      @reason.destroy_with_current(:destroyer)
      flash[:notice] = "Post flag reason deleted"
      respond_with(@reason) do |format|
        format.html { redirect_to(post_flag_reasons_path) }
      end
    end

    def reorder
      authorize(PostFlagReason)
      order = Array(params[:_json]).sort_by { |data| data[:order].to_i }.map { |data| data[:id].to_i }
      current_ids = PostFlagReason.pluck(:id)
      missing = current_ids - order
      extra = order - current_ids
      duplicate = order.select { |id| order.count(id) > 1 }.uniq

      return render_expected_error(400, "Missing ids: #{missing.join(', ')}") if missing.any?
      return render_expected_error(400, "Extra ids provided: #{extra.join(', ')}") if extra.any?
      return render_expected_error(400, "Duplicate ids provided: #{duplicate.join(', ')}") if duplicate.any?

      # renumbered from 1 in the order given
      orders = order.each_with_index.to_h { |id, index| [id, index + 1] }

      changes = PostFlagReason.apply_order!(orders)
      PostFlagReason.log_reorder(changes, CurrentUser.user) if changes != 0

      respond_to do |format|
        format.html { redirect_back_or_to(post_flag_reasons_path) }
        format.json { head(:no_content) }
      end
    end

    private

    def load_reason
      @reason = PostFlagReason.find(params[:id])
    end
  end
end
