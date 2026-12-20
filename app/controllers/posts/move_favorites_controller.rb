# frozen_string_literal: true

module Posts
  class MoveFavoritesController < ApplicationController
    openapi_skip(:show)

    respond_to(:html, :json)

    def show
      @post = authorize(Post.find(params[:id]), :move_favorites?)
      respond_with(@post)
    end

    openapi("Move Post Favorites To Parent", "You must be able to approve posts.", tag: "Posts") do
      returns(Post, status: 201)
      errors(403, 404)
    end
    def create
      @post = authorize(Post.find(params[:id]), :move_favorites?)
      @post.give_favorites_to_parent(CurrentUser.user)
      @post.give_votes_to_parent(CurrentUser.user)
      respond_with(@post)
    end
  end
end
