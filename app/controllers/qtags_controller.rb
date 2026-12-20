# frozen_string_literal: true

class QtagsController < ApplicationController
  respond_to(:json, :html)

  openapi("List Posts With Qtag", "The posts that have a qtag in their description.", tag: "Posts") do
    path(:id, :string, "The qtag.")
    paginated
    returns([Post])
  end
  def show
    @posts = Post.where.any(qtags: params[:id]).paginate(params[:page], limit: params[:limit])
    respond_with(@posts)
  end
end
