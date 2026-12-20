# frozen_string_literal: true

module Posts
  class DeletionsController < ApplicationController
    respond_to(:html, :json)

    def index
      @search_params = search_params(PostDeletion)
      deletions = authorize(PostDeletion).html_includes(request, :deleter, :undeleter, post: %i[uploader deletions])
                                         .search_current(@search_params)
      # posts that were undeleted are only shown when searching for something they could be in
      deletions = deletions.active if @search_params.values_at(:id, :post_id, :is_undeleted, :undeleted_at).all?(&:blank?)
      @post_deletions = deletions.paginate(params[:page], limit: params[:limit])
      respond_with(@post_deletions)
    end

    def show
      @post_deletion = authorize(PostDeletion.find(params[:id]))
      respond_with(@post_deletion) do |format|
        format.html { redirect_to(post_deletions_path(search: { id: @post_deletion.id })) }
      end
    end
  end
end
