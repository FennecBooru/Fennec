# frozen_string_literal: true

class StaffWiki < ApplicationRecord
  belongs_to_user(:creator, ip: true, clones: :updater)
  belongs_to_user(:updater, ip: true)
  belongs_to_user(:claimant, optional: true)
  resolvable(:destroyer)
  revertible do |version|
    self.title = version.title
    self.body = version.body
  end

  has_many(:versions, -> { order("staff_wiki_versions.id": :asc) }, class_name: "StaffWikiVersion", dependent: :destroy)
  has_many(:references, class_name: "StaffWikiRef", dependent: :destroy)
  # other pages that reference this one
  has_many(:staff_wiki_refs, as: :related, dependent: :destroy)

  normalizes(:body, with: ->(body) { body.gsub("\r\n", "\n") })
  validates(:title, presence: true, length: { maximum: 100 }, uniqueness: { case_sensitive: false })
  validates(:body, length: { maximum: -> { AdminConfig.instance.wiki_page_max_size } })

  after_create(:create_reference, if: -> { related_type.present? && related_id.present? })
  after_destroy(:log_destroy)
  after_save(:create_version, if: -> { saved_change_to_title? || saved_change_to_body? })

  # a reference to add when creating the page, from the links on user and artist pages
  attr_accessor(:edit_reason, :related_type, :related_id)

  module SearchMethods
    def query_dsl
      super
        .field(:title, ilike: true)
        .field(:body_matches, :body)
        .field(:ip_addr, :creator_ip_addr)
        .field(:updater_ip_addr)
        .custom(:editor_id, ->(q, v) { q.where(id: StaffWikiVersion.where(updater_id: v).select(:staff_wiki_id)) })
        .association(:creator)
        .association(:updater)
        .association(:claimant)
    end

    def default_order
      order(updated_at: :desc)
    end

    def apply_order(params)
      order_with({ title: { "staff_wikis.title": :asc } }, params[:order])
    end

    def referencing(record)
      where(id: StaffWikiRef.where(related: record).select(:staff_wiki_id))
    end
  end

  extend(SearchMethods)

  def create_version
    versions.create(updater: updater, title: title, body: body, reason: edit_reason)
  end

  def create_reference
    references.create(related_type: related_type.to_s.classify, related_id: related_id)
  end

  def log_destroy
    StaffAuditLog.log!(destroyer, :staff_wiki_destroy, target_id: id, title: title)
  end

  # pages referencing the same users or artists
  def related_pages
    refs = references.where(related_type: %w[User Artist])
    others = refs.map { |ref| StaffWikiRef.where(related_type: ref.related_type, related_id: ref.related_id) }.reduce(:or)
    return StaffWiki.none if others.nil?
    StaffWiki.where(id: others.select(:staff_wiki_id)).where.not(id: id).order(:title)
  end

  def involved_users
    User.where(id: versions.select(:updater_id))
  end

  def self.available_includes
    %i[creator updater claimant references]
  end
end
