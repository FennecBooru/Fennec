# frozen_string_literal: true

class PostDeletionPolicy < ApplicationPolicy
  def permitted_search_params
    params = super + %i[reason_matches deleter_id deleter_name uploader_id uploader_name post_id post_tags_match is_undeleted undeleted_at] + nested_search_params(post: Post)
    params << :ip_addr if can_search_ip_addr?
    params
  end
end
