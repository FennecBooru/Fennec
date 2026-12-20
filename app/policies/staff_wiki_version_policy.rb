# frozen_string_literal: true

class StaffWikiVersionPolicy < ApplicationPolicy
  def index?
    user.is_staff?
  end

  def diff?
    index?
  end

  def permitted_search_params
    params = super + %i[updater_id updater_name staff_wiki_id title body] + nested_search_params(updater: User, staff_wiki: StaffWiki)
    params += %i[ip_addr] if can_search_ip_addr?
    params
  end
end
