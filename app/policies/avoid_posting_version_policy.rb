# frozen_string_literal: true

class AvoidPostingVersionPolicy < ApplicationPolicy
  def permitted_search_params
    params = super + %i[updater_name updater_id tag_name tag_id category_id is_active] + nested_search_params(updater: User, avoid_posting: AvoidPosting, tag: Tag)
    params += %i[ip_addr] if can_search_ip_addr?
    params
  end

  def api_attributes
    attr = super + %i[tag_id tag_name]
    attr -= %i[staff_notes] unless user.is_janitor?
    attr
  end
end
