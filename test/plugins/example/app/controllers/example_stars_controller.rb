# frozen_string_literal: true

class ExampleStarsController < ApplicationController
  requires_feature(:example_stars)
  respond_to(:html, :json)

  def index
    @stars = authorize(ExampleStar).search_current(search_params(ExampleStar)).paginate(params[:page], limit: params[:limit])
    respond_with(@stars)
  end

  def create
    @star = authorize(ExampleStar.new_with_current(:creator, permitted_attributes(ExampleStar)))
    @star.save
    respond_with(@star, location: example_stars_path)
  end

  def destroy
    @star = authorize(ExampleStar.find(params[:id]))
    @star.destroy_with_current(:destroyer)
    respond_with(@star, location: example_stars_path)
  end
end
