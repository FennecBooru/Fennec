# frozen_string_literal: true

class PostDeletion < ApplicationRecord
  belongs_to(:post)
  belongs_to_user(:deleter, ip: true)
  belongs_to_user(:undeleter, ip: true, optional: true)

  validates(:reason, presence: true)
  after_commit(:update_post_index, on: %i[create update])

  scope(:active, -> { where(is_undeleted: false) })
  scope(:undeleted, -> { where(is_undeleted: true) })

  def mark_undeleted!(user)
    update!(is_undeleted: true, undeleter: user, undeleted_at: Time.current)
  end

  def update_post_index
    post.update_index
  end

  module SearchMethods
    def post_tags_match(query, user)
      where(post_id: Post.tag_match_sql(query, user))
    end

    def query_dsl
      super
        .field(:reason_matches, :reason)
        .field(:post_id)
        .field(:undeleted_at)
        .field(:ip_addr, :deleter_ip_addr)
        .custom(:is_undeleted, ->(q, v) { v == "any" ? q : q.where(is_undeleted: v.to_s.truthy?) })
        .custom(:uploader_id, ->(q, v) { q.where(post_id: Post.where(uploader_id: v.to_s.split(",").map(&:to_i)).select(:id)) }, type: :integer, multi: true)
        .custom(:uploader_name, ->(q, v) { q.where(post_id: Post.where(uploader_id: User.name_to_id(v)).select(:id)) })
        .custom(:post_tags_match, ->(q, v, user) { q.post_tags_match(v, user) })
        .association(:deleter)
        .association(:undeleter)
        .association(:post)
    end
  end

  extend(SearchMethods)

  def self.available_includes
    %i[post]
  end
end
