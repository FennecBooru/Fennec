# frozen_string_literal: true

class AvoidPostingVersion < ApplicationRecord
  belongs_to_user(:updater, ip: true)
  belongs_to(:avoid_posting)
  has_one(:tag, through: :avoid_posting)
  delegate(:tag_id, :tag_name, :category_id, to: :avoid_posting)

  openapi_schema do
    field(:tag_id, :integer)
    field(:tag_name, :string)
  end

  def status
    if is_active?
      "Active"
    else
      "Deleted"
    end
  end

  def previous
    AvoidPostingVersion.where(avoid_posting_id: avoid_posting_id).where(AvoidPostingVersion.arel(:updated_at).lt(updated_at)).order(updated_at: :desc).first
  end

  module SearchMethods
    def apply_order(params)
      order_with({
        avoid_posting_id: { avoid_posting_id: :desc },
        tag_id:           -> { joins(:avoid_posting).order("avoid_postings.tag_id": :desc) },
        tag_id_asc:       -> { joins(:avoid_posting).order("avoid_postings.tag_id": :asc) },
        tag_id_desc:      -> { joins(:avoid_posting).order("avoid_postings.tag_id": :desc) },
        tag_name:         -> { joins(:tag).order("tags.name": :asc) },
        tag_name_asc:     -> { joins(:tag).order("tags.name": :asc) },
        tag_name_desc:    -> { joins(:tag).order("tags.name": :desc) },
      }, params[:order])
    end

    def query_dsl
      super
        .field(:is_active)
        .field(:avoid_posting_id)
        .field(:ip_addr, :updater_ip_addr)
        .field(:tag_id, "avoid_postings.tag_id") { |q| q.joins(:avoid_posting) }
        .field(:tag_name, "tags.name") { |q| q.joins(avoid_posting: :tag) }
        .field(:category_id, "tags.category_id") { |q| q.joins(avoid_posting: :tag) }
        .association(:updater)
        .association(:avoid_posting)
        .association(avoid_posting: :tag)
    end
  end

  extend(SearchMethods)

  def self.available_includes
    %i[tag updater avoid_posting]
  end
end
