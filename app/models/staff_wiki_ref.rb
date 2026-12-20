# frozen_string_literal: true

class StaffWikiRef < ApplicationRecord
  # cleared before the association is loaded with it
  before_validation { self.related_type = nil unless StaffWikiRef.types.include?(related_type) }

  belongs_to(:staff_wiki)
  belongs_to(:related, polymorphic: true)

  validates(:related_type, inclusion: { in: ->(_) { StaffWikiRef.types } })
  validates(:related_id, uniqueness: { scope: %i[staff_wiki_id related_type], message: "is already referenced" })
  validate(:validate_not_self)

  TYPES = %w[User Artist StaffWiki].freeze

  def self.types
    TYPES
  end

  def validate_not_self
    errors.add(:base, "A page can't reference itself") if related_type == "StaffWiki" && related_id == staff_wiki_id
  end

  def self.available_includes
    %i[staff_wiki]
  end
end
