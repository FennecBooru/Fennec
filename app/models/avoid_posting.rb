# frozen_string_literal: true

class AvoidPosting < ApplicationRecord
  belongs_to_user(:creator, ip: true, clone: :updater)
  belongs_to_user(:updater, ip: true)
  soft_deletable(:is_active)
  resolvable(:destroyer)
  belongs_to(:tag)
  has_one(:artist, through: :tag)
  has_many(:versions, -> { order("avoid_posting_versions.id": :asc) }, class_name: "AvoidPostingVersion", dependent: :destroy)
  attr_reader(:artist_attributes)
  # the category for a tag that doesn't exist yet
  attr_accessor(:category)

  openapi_schema do
    field(:tag_name, :string)
    field(:category_id, :integer)
  end

  validates(:tag_id, uniqueness: { message: "already has an avoid posting entry" }, unless: -> { tag&.new_record? })
  validates(:details, length: { maximum: 1024 })
  validates(:staff_notes, length: { maximum: 4096 })
  validate(:validate_category, if: -> { tag.present? && (new_record? || tag_id_changed?) })
  validate(:validate_artist, if: -> { @artist_attributes.present? })
  before_save(:save_artist, if: -> { @artist_attributes.present? })
  after_create(:create_version)
  after_update(:create_version, if: :saved_change_to_watched_attributes?)
  after_commit(:invalidate_cache)

  modactions(:avoid_posting)
    .add(:create, :creator, on: :create) { { tag_name: tag_name } }
    .add(:update, :updater, on: :update, if: :saved_change_to_watched_attributes_except_is_active?) do
      { tag_name: tag_name }
        .tap { |h| h.merge!({ details: details, old_details: details_before_last_save }) if saved_change_to_details? }
        .tap { |h| h.merge!({ staff_notes: staff_notes, old_staff_notes: staff_notes_before_last_save }) if saved_change_to_staff_notes? }
    end
    .add(:undelete, :updater, on: :update, if: -> { saved_change_to_is_active? && is_active? }) { { tag_name: tag_name } }
    .add(:delete, :updater, on: :update, if: -> { saved_change_to_is_active? && !is_active? }) { { tag_name: tag_name } }
    .add(:destroy, :destroyer, on: :destroy) { { tag_name: tag_name } }

  def saved_change_to_watched_attributes?
    saved_change_to_is_active? || saved_change_to_watched_attributes_except_is_active?
  end

  def saved_change_to_watched_attributes_except_is_active?
    saved_change_to_details? || saved_change_to_staff_notes?
  end

  def create_version
    AvoidPostingVersion.create({
      avoid_posting: self,
      updater:       updater,
      details:       details,
      staff_notes:   staff_notes,
      is_active:     is_active,
    })
  end

  def status
    if is_active?
      "Active"
    else
      "Deleted"
    end
  end

  module CategoryMethods
    extend(ActiveSupport::Concern)

    class_methods do
      # The categories set in the admin config that exist, in tag category order
      def categories
        names = AdminConfig.instance.avoid_posting_categories.split
        TagCategory.categories.select { |c| c.values.intersect?(names) }
      end

      def category_ids
        categories.map(&:id)
      end
    end

    def category_id
      tag&.category_id
    end

    def tag_category
      TagCategory.get(category_id)
    end

    def artist?
      category_id.present? && category_id == TagCategory.artist
    end

    # Entries in categories that aren't in the admin config are kept, but aren't shown or enforced
    def enforced?
      Feature.enabled?(:avoid_posting) && is_active? && AvoidPosting.category_ids.include?(category_id)
    end

    def validate_category
      if tag.new_record? && tag.invalid?
        tag.errors.full_messages.each { |message| errors.add(:tag, message) }
        return
      end
      return if AvoidPosting.category_ids.include?(tag.category_id)
      allowed = AvoidPosting.categories.map(&:name).to_sentence(last_word_connector: ", or ", two_words_connector: " or ")
      errors.add(:tag, allowed.present? ? "must be in the #{allowed} category" : "cannot be added, no categories are enabled")
    end
  end

  module TagMethods
    delegate(:name, to: :tag, prefix: true, allow_nil: true)

    # Uses an existing tag (after aliases), or creates it in the category given
    def tag_name=(name)
      name = Tag.normalize_name(name.to_s)
      if name.blank?
        self.tag = nil
        return
      end
      name = TagAlias.to_aliased([name]).first
      self.tag = Tag.find_by(name: name) || Tag.new(name: name, category_id: TagCategory.get(category)&.id || TagCategory.default_id, creator: creator, reason: "avoid posting creation")
    end
  end

  module ArtistMethods
    delegate(:other_names, :other_names_string, :linked_user_id, :linked_user, to: :artist, allow_nil: true)

    def artist_notices
      @artist_notices ||= []
    end

    # Only used for artist entries. On create the name is the tag name when no tag was given, after that it renames the artist
    def artist_attributes=(attributes)
      attributes = attributes.to_h.symbolize_keys
      if new_record? && tag.nil? && attributes[:name].present?
        self.category ||= TagCategory.artist
        self.tag_name = attributes[:name]
      end
      @artist_attributes = attributes.except(:id)
    end

    def artist_for_update
      return unless artist?
      @artist_for_update ||= begin
        artist = tag.artist || Artist.new(name: tag.name)
        artist.creator ||= creator
        artist.updater = updater || creator
        attributes = @artist_attributes.dup
        attributes.delete(:name) if new_record? || attributes[:name].blank?
        # when creating, existing other names and linked users are kept and the given names are added
        if new_record? && artist.other_names.present? && (attributes.key?(:other_names_string) || attributes.key?(:other_names))
          names = attributes.delete(:other_names_string).try(:split) || attributes.delete(:other_names)
          attributes.delete(:other_names)
          if names.present?
            attributes[:other_names] = (artist.other_names + names).uniq
            artist_notices << "Artist already had other names, the provided names were merged into the existing names"
          end
        end
        if artist.linked_user_id.present? && new_record? && attributes.key?(:linked_user_id)
          artist_notices << "Artist is already linked to \"#{artist.linked_user.name}\":/users/#{artist.linked_user_id}, no change was made" if attributes[:linked_user_id].present?
          attributes.delete(:linked_user_id)
        end
        artist.assign_attributes(attributes)
        artist
      end
    end

    def validate_artist
      artist = artist_for_update
      return if artist.nil? || artist.valid?
      artist.errors.full_messages.each { |message| errors.add(:artist, message) }
    end

    def save_artist
      artist = artist_for_update
      return if artist.nil? || (artist.persisted? && !artist.changed? && !artist.url_string_changed)
      tag.save! if tag.new_record?
      artist.save!
      # renaming the artist moves the entry to the new tag, see Artist#move_avoid_posting
      self.tag = Tag.find_by!(name: artist.name) if artist.name != tag.name
    end
  end

  module SearchMethods
    def search(params, user, visible: true)
      super.if(params[:is_active].nil?, -> { active })
    end

    def enforced
      return none unless Feature.enabled?(:avoid_posting)
      active.joins(:tag).where("tags.category_id": category_ids)
    end

    def query_dsl
      super
        .field(:is_active)
        .field(:tag_id)
        .field(:tag_name, "tags.name") { |q| q.joins(:tag) }
        .field(:category_id, "tags.category_id") { |q| q.joins(:tag) }
        .field(:artist_name, "artists.name") { |q| q.joins(:artist) }
        .field(:details)
        .field(:staff_notes)
        .field(:ip_addr, :creator_ip_addr)
        .field(:updater_ip_addr)
        .association(:creator)
        .association(:updater)
        .association(:tag)
        .association(:artist)
    end

    def apply_order(params)
      order_with({
        tag_id:        { tag_id: :desc },
        tag_name:      -> { joins(:tag).order("tags.name": :asc) },
        tag_name_asc:  -> { joins(:tag).order("tags.name": :asc) },
        tag_name_desc: -> { joins(:tag).order("tags.name": :desc) },
      }, params[:order])
    end
  end

  def header
    first = tag_name[0]
    if first =~ /\d/
      "#"
    elsif first =~ /[a-z]/
      first.upcase
    else
      "?"
    end
  end

  def all_names
    return tag_name.tr("_", " ") if other_names.blank?
    "#{tag_name} / #{other_names.join(' / ')}".tr("_", " ")
  end

  def pretty_details
    return details if details.present?
    return "Only the artist is allowed to post." if artist? && linked_user_id.present?
    ""
  end

  def invalidate_cache
    Cache.delete(AvoidPosting.list_cache_key)
  end

  # changes with the categories, so the list is rebuilt when they do
  def self.list_cache_key
    "avoid_posting_list:#{AdminConfig.instance.avoid_posting_categories.split.join(',')}:#{TagCategory.version}"
  end

  include(CategoryMethods)
  include(TagMethods)
  include(ArtistMethods)
  extend(SearchMethods)

  def self.available_includes
    %i[tag artist creator updater]
  end
end
