# frozen_string_literal: true

class ExampleStarsController < ApplicationController
  requires_feature(:example_stars)
  respond_to(:html, :json)

  openapi("Search Example Stars") do
    search(ExampleStar)
    returns([ExampleStar])
  end
  def index
    @stars = authorize(ExampleStar).search_current(search_params(ExampleStar)).paginate(params[:page], limit: params[:limit])
    respond_with(@stars)
  end

  openapi("Create Example Star") do
    body(ExampleStar, required: %i[post_id])
    returns(ExampleStar, status: 201)
    errors(403, 422)
  end
  def create
    @star = authorize(ExampleStar.new_with_current(:creator, permitted_attributes(ExampleStar)))
    @star.save
    respond_with(@star, location: example_stars_path)
  end

  openapi("Delete Example Star") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @star = authorize(ExampleStar.find(params[:id]))
    @star.destroy_with_current(:destroyer)
    respond_with(@star, location: example_stars_path)
  end
end
