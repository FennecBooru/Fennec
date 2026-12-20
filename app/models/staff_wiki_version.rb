# frozen_string_literal: true

class StaffWikiVersion < ApplicationRecord
  belongs_to(:staff_wiki)
  belongs_to_user(:updater, ip: true)

  module SearchMethods
    def query_dsl
      super
        .field(:staff_wiki_id)
        .field(:title)
        .field(:body)
        .field(:ip_addr, :updater_ip_addr)
        .association(:updater)
        .association(:staff_wiki)
    end
  end

  extend(SearchMethods)

  def previous
    return @previous if defined?(@previous)

    @previous = StaffWikiVersion.where(staff_wiki_id: staff_wiki_id).where.lt(id: id).order(id: :desc).first
  end

  def self.available_includes
    %i[updater staff_wiki]
  end
end
