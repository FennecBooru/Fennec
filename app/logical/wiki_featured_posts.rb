# frozen_string_literal: true

# For wiki pages and their versions
module WikiFeaturedPosts
  extend(ActiveSupport::Concern)

  included do
    array_attribute(:featured_posts, parse: /\d+/, cast: :to_i)
  end

  def featured_post_records
    return [] if featured_posts.blank?
    Post.where(id: featured_posts).includes(:media_asset).in_order_of(:id, featured_posts).to_a
  end
end
