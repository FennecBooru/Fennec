# frozen_string_literal: true

# an e621 search that's imported again every few hours, only getting what's new
class ArchiveImportSubscription < ApplicationRecord
  belongs_to_user(:creator, ip: true)
  has_many(:imports, class_name: "ArchiveImport", foreign_key: :subscription_id, inverse_of: :subscription, dependent: :nullify)

  validates(:query, presence: true)
  validates(:interval_hours, numericality: { only_integer: true, greater_than: 0 })

  module SearchMethods
    def query_dsl
      super
        .field(:query, like: true)
        .association(:creator)
    end
  end

  extend(SearchMethods)

  def self.check_due!
    find_each { |subscription| subscription.check! if subscription.due? }
  end

  def due?
    return false if imports.exists?(status: %w[pending processing])
    last_checked_at.nil? || last_checked_at <= interval_hours.hours.ago
  end

  def check!
    query = last_e621_id ? "#{self.query} id:>#{last_e621_id}" : self.query
    ArchiveImport.create!(creator: creator, creator_ip_addr: creator_ip_addr, kind: "e621", query: query, import_pools: import_pools, subscription: self).tap(&:queue)
  end

  def checked!(e621_id)
    update!(last_checked_at: Time.current, last_e621_id: [last_e621_id, e621_id].compact.max)
  end

  def last_import
    imports.order(:id).last
  end

  def self.available_includes
    %i[creator]
  end
end
