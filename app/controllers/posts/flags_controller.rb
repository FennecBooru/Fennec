# frozen_string_literal: true

module Posts
  class FlagsController < ApplicationController
    respond_to(:html, :json)
    # existing flags can still be viewed and removed
    requires_feature(:post_flags, only: %i[new create])

    openapi("Search Post Flags") do
      search(PostFlag)
      returns([PostFlag])
    end
    def index
      @search_params = search_params(PostFlag)
      @post_flags = authorize(PostFlag).html_includes(request, :creator, post: %i[flags uploader approver])
                                       .search_current(@search_params)
                                       .paginate(params[:page], limit: params[:limit])
      respond_with(@post_flags)
    end

    openapi("Get Post Flag") do
      returns(PostFlag)
      errors(404)
    end
    def show
      @post_flag = authorize(PostFlag.find(params[:id]))
      respond_with(@post_flag) do |format|
        format.html { redirect_to(post_flags_path(search: { id: @post_flag.id })) }
      end
    end

    def new
      @post_flag = authorize(PostFlag.new_with_current(:creator, permitted_attributes(PostFlag)))
      @post = Post.find(params[:post_flag].try(:[], :post_id))
      respond_with(@post_flag)
    end

    openapi("Create Post Flag") do
      body(PostFlag, required: %i[post_id reason_name]) do
        field(:reason_name, :string, "The name of a flag reason.")
        field(:parent_id, :integer, "The ID of the parent post, if the reason needs one.")
      end
      returns(PostFlag, status: 201)
      errors(403, 422)
    end
    def create
      @post_flag = authorize(PostFlag.new_with_current(:creator, permitted_attributes(PostFlag)))
      with_idempotency_token(PostFlag) { @post_flag.save }
      respond_with(@post_flag) do |format|
        format.html do
          if @post_flag.errors.empty?
            redirect_to(post_path(id: @post_flag.post_id))
          else
            @post = Post.find(params[:post_flag][:post_id])
            respond_with(@post_flag)
          end
        end
      end
    end

    openapi("Unflag Post", "You must be able to approve posts.", path: "/posts/{post_id}/flag") do
      param(:approval, :string, "Also approves the post if it's `approve`.", enum: %w[approve])
      returns(204)
      errors(403, 404)
    end
    def destroy
      @post = Post.find(params[:post_id])
      authorize(PostFlag)
      @post.unflag!(CurrentUser.user)
      if params[:approval] == "approve" && @post.is_approvable?(CurrentUser.user)
        @post.approve!(CurrentUser.user)
      end
      respond_with(nil)
    end
  end
end
