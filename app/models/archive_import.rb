# frozen_string_literal: true

class ArchiveImport < ApplicationRecord
  belongs_to_user(:creator, ip: true)
  has_many(:items, class_name: "ArchiveImportItem", dependent: :delete_all)
  belongs_to(:subscription, class_name: "ArchiveImportSubscription", optional: true)
  enum(:status, %i[pending processing completed failed].index_with(&:to_s))

  openapi_schema do
    field(:counts, :object, "How many items have each status.") do
      ArchiveImport.statuses.each_key { |status| field(status, :integer, required: false) }
    end
  end

  validates(:kind, inclusion: { in: ->(_) { ArchiveImports.sources.keys } })
  validate(:validate_source, on: :create)

  module SearchMethods
    def query_dsl
      super
        .field(:kind)
        .field(:status)
        .field(:path, like: true)
        .field(:query, like: true)
        .association(:creator)
    end
  end

  extend(SearchMethods)

  def self.pools_available?
    Feature.enabled?(:pools)
  end

  def source
    ArchiveImports.source(kind)
  end

  def description
    source.describe ? source.describe.call(self) : source.label
  end

  # shared by everything during an import, so the time between requests is kept
  def e621_client
    @e621_client ||= ArchiveImports::E621Client.new
  end

  def validate_source
    source.validate&.call(self) if ArchiveImports.sources.key?(kind)
  end

  def queue
    ArchiveImportJob.perform_later(id)
  end

  def process!
    update!(status: "processing", status_message: nil)
    source.scan.call(self)
    items.pending.find_each(&:import!)
    messages = ArchiveImports.import_hooks.values.flat_map { |hook| Array(hook.call(self)) }
    update!(status: "completed", status_message: messages.join("; ").presence)
    subscription&.checked!(items.maximum(:e621_id))
  rescue StandardError => e
    update!(status: "failed", status_message: e.message)
  end

  def retry!
    items.failed.update_all(status: "pending", status_message: nil, updated_at: Time.current)
    update!(status: "pending", status_message: nil)
    queue
  end

  def counts
    items.group(:status).count
  end

  def self.available_includes
    %i[creator]
  end
end
