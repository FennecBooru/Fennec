# frozen_string_literal: true

class Tag < ApplicationRecord
  has_one(:wiki_page, foreign_key: "title", primary_key: "name")
  has_one(:artist, foreign_key: "name", primary_key: "name")
  has_one(:avoid_posting)
  has_one(:antecedent_alias, -> { active }, class_name: "TagAlias", foreign_key: "antecedent_name", primary_key: "name")
  has_many(:consequent_aliases, -> { active }, class_name: "TagAlias", foreign_key: "consequent_name", primary_key: "name")
  has_many(:antecedent_implications, -> { active }, class_name: "TagImplication", foreign_key: "antecedent_name", primary_key: "name")
  has_many(:consequent_implications, -> { active }, class_name: "TagImplication", foreign_key: "consequent_name", primary_key: "name")
  has_many(:versions, class_name: "TagVersion")
  has_many(:followers, class_name: "TagFollower")

  validates(:name, uniqueness: true, tag_name: true, on: :create)
  validates(:name, length: { minimum: 1, maximum: 100 })
  validates(:category_id, inclusion: { in: ->(_) { TagCategory.ids }, message: "is not a tag category" })
  validate(:user_can_create_tag?, on: :create)
  validate(:user_can_change_category?, if: -> { category_id_changed? && !@automatic_category })
  validate(:validate_deprecation_requires_wiki_page, if: -> { is_deprecated? && is_deprecated_changed? })

  before_validation(:set_automatic_tag_category, on: :create)
  before_save(:update_category, if: :category_id_changed?)
  before_save(:update_prevent_group_tagging, if: :prevent_group_tagging_changed?)
  before_save(:lock_when_deprecated, if: :is_deprecated?)
  after_create(:create_version)
  after_update(:create_version, if: :saved_change_to_watched_attributes?)
  belongs_to(:category, class_name: "TagCategory", counter_cache: :tag_count, optional: true, inverse_of: :tags)
  belongs_to_user(:creator, ip: true, clones: :updater)
  resolvable(:updater)

  attribute(:category_id, :integer, default: -> { TagCategory.default_id })
  attr_accessor(:reason)

  scope(:in_category, ->(category) { where(category_id: TagCategory.get(category)&.id) })

  # Tag.artist etc, scoped to the category with that name or alias. Only defined for categories
  # that exist, use in_category when the category might not
  def self.method_missing(name, *args, &)
    return super unless args.empty? && !block_given? && name.match?(TagCategory::NAME_REGEX) && TagCategory.get(name.to_s)
    in_category(name.to_s)
  end

  def self.respond_to_missing?(name, include_private = false)
    (name.match?(TagCategory::NAME_REGEX) && TagCategory.get(name.to_s).present?) || super
  end
  scope(:empty, -> { where.lteq(post_count: 0) })
  scope(:nonempty, -> { where.gt(post_count: 0) })

  def saved_change_to_watched_attributes?
    saved_change_to_category_id? || saved_change_to_is_locked? || saved_change_to_is_deprecated?
  end

  def self.grouping(tag_names, disable_cache: false)
    if disable_cache
      found = Tag.where(name: Array(tag_names), prevent_group_tagging: true).pluck(:name)
      tag_names.index_with { |tag| found.include?(tag) }
    else
      found = Cache.read_multi(Array(tag_names), "tpgt")
      not_found = tag_names - found.keys
      if not_found.any?
        truthy = Tag.where(name: not_found, prevent_group_tagging: true).pluck(:name)
        falsy = not_found - truthy
        Cache.write_multi(**truthy.to_h { |name| ["tpgt:#{name}", true] }, **falsy.to_h { |name| ["tpgt:#{name}", false] })
        found.merge!({ **truthy.index_with { true }, **falsy.index_with { false } })
      end
      found
    end
  end

  module CountMethods
    extend(ActiveSupport::Concern)

    module ClassMethods
      def increment_post_counts(tag_names)
        return if tag_names.empty?

        Tag.where(name: tag_names).order(:name).lock("FOR UPDATE").pluck(1)
        Tag.where(name: tag_names).update_all("post_count = post_count + 1")
      end

      def decrement_post_counts(tag_names)
        return if tag_names.empty?

        Tag.where(name: tag_names).order(:name).lock("FOR UPDATE").pluck(1)
        Tag.where(name: tag_names).update_all("post_count = post_count - 1")
      end

      def clean_up_negative_post_counts!
        Tag.where.lt(post_count: 0).find_each do |tag|
          tag_alias = TagAlias.where(status: %w[active processing], antecedent_name: tag.name).first
          tag.fix_post_count
          tag_alias&.consequent_tag&.fix_post_count
        end
      end
    end

    def real_post_count
      @real_post_count ||= Post.tag_match_system(name, resolve_aliases: false).count_only
    end

    def fix_post_count
      update_column(:post_count, real_post_count)
    end
  end

  module CategoryMethods
    module ClassMethods
      def category_for(tag_name)
        Cache.fetch("tc:#{tag_name}") do
          Tag.where(name: tag_name).pick(:category_id) || TagCategory.default_id
        end
      end

      def categories_for(tag_names, disable_cache: false)
        if disable_cache
          tag_cats = {}
          Tag.where(name: Array(tag_names)).select(%i[id name category_id]).find_each do |tag|
            tag_cats[tag.name] = tag.category_id
          end
          tag_cats
        else
          found = Cache.read_multi(Array(tag_names), "tc")
          not_found = tag_names - found.keys
          if not_found.any?
            # XXX: Is multi_write worth it here? Normal usage of this will be short put lists and then never touched.
            Tag.where(name: not_found).select(%i[id name category_id]).find_each do |tag|
              Cache.write("tc:#{tag.name}", tag.category_id)
              found[tag.name] = tag.category_id
            end
          end
          found
        end
      end

      def category_for_value(value)
        TagCategory.reverse_mapping[value]&.capitalize || TagCategory.deleted_name(value)
      end
    end

    def self.included(mod)
      mod.extend(ClassMethods)
    end

    def category_name
      TagCategory.get(category_id)&.title || TagCategory.deleted_name(category_id)
    end

    def update_category_post_counts!
      Post.with_timeout(30_000, nil) do
        Post.sql_raw_tag_match(name).find_each do |post|
          post.update_typed_tags # does not save
          post.save!
          post.update_pool_artists
          post.update_index
        end
      end
    end

    def update_category_post_counts
      UpdateTagCategoryJob.perform_later(id)
    end

    def update_category_cache
      Cache.write("tc:#{name}", category_id)
    end

    def user_can_change_category?
      cat = TagCategory.get(category_id)
      return false unless cat
      # checked against the old category, the entry sees the new one
      if persisted? && avoid_posting&.is_active? && Feature.enabled?(:avoid_posting) && AvoidPosting.category_ids.include?(category_id_was) && !updater&.can_edit_avoid_posting_entries?
        errors.add(:category_id, "cannot be changed while the tag is on the avoid posting list")
        return false
      end
      unless cat.can_use?(updater)
        errors.add(:category_id, "can only be used by #{User::Levels.id_to_name(cat.min_level).pluralize} and above")
        return false
      end
      if cat.suffixes.present? && cat.suffixes.none? { |s| name&.ends_with?("_(#{s})") }
        errors.add(:category_id, "can only be applied to tags that end with #{cat.suffixes.map { |s| "'_(#{s})'" }.join(', ')}")
        false
      end
    end

    def update_category
      update_category_cache
      update_category_post_counts unless new_record?
    end

    def update_prevent_group_tagging
      Cache.write("tpgt:#{name}", prevent_group_tagging)
    end

    def create_version
      TagVersion.create(tag_id:                id,
                        updater:               updater,
                        updater_ip_addr:       updater_ip_addr,
                        category_id:           category_id.to_i,
                        is_locked:             is_locked?,
                        is_deprecated:         is_deprecated?,
                        prevent_group_tagging: prevent_group_tagging?,
                        reason:                reason || "")
    end

    # tag.artist? etc, true if the tag is in the category with that name or alias. Methods that
    # already exist, like ActiveRecord's invalid?, aren't affected
    def method_missing(name, *args, &)
      category_name = name.to_s.delete_suffix("?")
      return super unless args.empty? && !block_given? && name.end_with?("?") && category_name.match?(TagCategory::NAME_REGEX)
      return super if self.class.attribute_names.include?(category_name)
      category_id.present? && category_id == TagCategory.get(category_name)&.id
    end

    def respond_to_missing?(name, include_private = false)
      category_name = name.to_s.delete_suffix("?")
      (name.end_with?("?") && category_name.match?(TagCategory::NAME_REGEX) && TagCategory.get(category_name).present?) || super
    end
  end

  module NameMethods
    def normalize_name(name)
      name.to_s.unicode_normalize(:nfc).downcase.strip.tr(" ", "_").to_s
    end

    def find_by_normalized_name(name)
      find_by(name: normalize_name(name))
    end

    def find_by_name_list(names)
      names = names.to_h { |x| [normalize_name(x), nil] }
      existing = Tag.where(name: names.keys).to_a
      existing.each do |x|
        names[x.name] = x
      end
      names
    end

    def find_or_create_by_name_list(names, user:, reason: nil, artist: false)
      names = names.map { |x| normalize_name(x) }
      names = names.to_h do |x|
        if x =~ /\A(#{TagCategory.regexp}):(.+)\Z/
          [$2, $1]
        else
          [x, nil]
        end
      end

      existing = Tag.where(name: names.keys).to_a
      existing.each do |tag|
        cat = names[tag.name]
        category_id = TagCategory.value_for(cat)
        if cat && category_id != tag.category_id
          if tag.category_editable_by_implicit?(user, artist: artist)
            tag.update(category_id: category_id, reason: reason, updater: user)
          else
            tag.errors.add(:category_id, "cannot be changed implicitly through a tag prefix")
          end
        end
        names.delete(tag.name)
      end

      names.each do |name, cat|
        existing << create_or_find_by_name(name, category: cat, user: user, reason: reason)
      end
      existing
    end

    # Another process (or a parallel_find_each thread) can create the same tag after our lookup. Depending
    # on when it commits, we either fail the uniqueness validation or hit the unique index on insert;
    # either way, use the tag it created
    def create_or_find_by_name(name, category:, user:, reason: nil)
      tag = Tag.create_or_find_by(name: name) do |t|
        t.category_id = TagCategory.value_for(category)
        t.reason = reason
        t.creator = user
      end
      return tag if tag.persisted? || !tag.errors.of_kind?(:name, :taken)
      Tag.find_by(name: name) || tag
    end

    def find_or_create_by_name(name, user:, reason: nil, artist: false)
      name = normalize_name(name)
      category = nil

      if name =~ /\A(#{TagCategory.regexp}):(.+)\Z/
        category = $1
        name = $2
      end

      tag = find_by(name: name)
      if tag
        if category
          category_id = TagCategory.value_for(category)
          # in case a category change hasn't propagated to this server yet,
          # force an update the local cache. This may get overwritten in the
          # next few lines if the category is changed.
          tag.update_category_cache

          unless category_id == tag.category_id
            if tag.category_editable_by_implicit?(user, artist: artist)
              tag.update(category_id: category_id, reason: reason, updater: user)
            else
              tag.errors.add(:category_id, "cannot be changed implicitly through a tag prefix")
            end
          end
        end

        tag
      else
        create_or_find_by_name(name, category: category, user: user, reason: reason)
      end
    end
  end

  module RelationMethods
    def update_related
      return unless should_update_related?

      self.related_tags = RelatedTagCalculator.calculate_from_sample_to_array(name).join(" ")
      self.related_tags_updated_at = Time.now
      fix_post_count if post_count > 20 && rand(post_count) <= 1
      save
    rescue ActiveRecord::StatementInvalid
      # Ignored
    end

    def update_related_if_outdated
      if Cache.fetch("urt:#{name}").nil? && should_update_related?
        TagUpdateRelatedJob.perform_later(id)
        Cache.write("urt:#{name}", true, expires_in: 10.minutes) # mutex to prevent redundant updates
      end
    end

    def related_cache_expiry
      base = Math.sqrt([post_count, 0].max)
      base.clamp(24, 24 * 30)
    end

    def should_update_related?
      related_tags.blank? || related_tags_updated_at.blank? || related_tags_updated_at < related_cache_expiry.hours.ago
    end

    def related_tag_array
      update_related_if_outdated
      related_tags.to_s.split(/ /).in_groups_of(2)
    end
  end

  module SearchMethods
    def query_dsl
      super
        .field(:is_locked)
        .field(:is_deprecated)
        .field(:prevent_group_tagging)
        .field(:category_id, multi: true)
        .field(:ip_addr, :creator_ip_addr)
        .field(:name, normalize: Tag.method(:normalize_name))
        .field(:name_matches, :name, normalize: Tag.method(:normalize_name))
        # ref: https://www.postgresql.org/docs/current/static/pgtrgm.html#idm46428634524336
        .custom(:fuzzy_name_matches, ->(q, v) { q.where("tags.name % ?", v) })
        .present(:has_wiki, "wiki_pages.id") { |q| q.left_outer_joins(:wiki_page) }
        .present(:has_artist, "artists.id") { |q| q.left_outer_joins(:artist) }
        .association(:creator)
    end

    # ref: https://www.postgresql.org/docs/current/static/pgtrgm.html#idm46428634524336
    def order_similarity(name)
      # trunc(3 * sim) reduces the similarity score from a range of 0.0 -> 1.0 to just 0, 1, or 2.
      # This groups tags first by approximate similarity, then by largest tags within groups of similar tags.
      order(Arel.sql("trunc(3 * similarity(name, #{connection.quote(name)})) DESC"), "post_count DESC", "name DESC")
    end

    def name_matches(name)
      where.like(name: normalize_name(name))
    end

    def search(params, user)
      q = super
      q = q.nonempty if params[:hide_empty].blank? || params[:hide_empty].to_s.truthy?
      q
    end

    def apply_order(params)
      order_with({
        name:       { "tags.name": :asc },
        count:      { "tags.post_count": :desc },
        similarity: -> { order_similarity(params[:fuzzy_name_matches]) if params[:fuzzy_name_matches].present? },
      }, params[:order])
    end
  end

  module FollowerMethods
    def follow!(user)
      return if followers.exists?(user: user)
      raise(TagFollower::AliasedTagError) if antecedent_alias.present?
      last_post = Post.sql_raw_tag_match(name).order(id: :asc).last
      followers.create(user: user, last_post: last_post)
    end

    def unfollow!(user)
      return unless followers.exists?(user: user)
      followers.find_by(user: user).destroy
    end
  end

  def category_editable_by_implicit?(user, artist: false)
    return false unless user.is_janitor? || artist
    return false if is_locked?
    return false if post_count >= AdminConfig.get_user(:tag_type_edit_implicit_limit, user)
    true
  end

  def category_editable_by?(user)
    return false if is_locked? && !user.is_admin?
    return false if TagCategory.get(category_id)&.can_use?(user) == false
    return true if post_count < AdminConfig.get_user(:tag_type_edit_limit, user)
    false
  end

  # Automatic tags start out in their own category however they're first used, unless another category was asked for
  def set_automatic_tag_category
    return unless category_id == TagCategory.default_id && Autotagger::TAG_NAMES.include?(name)
    self.category_id = Autotagger.category_for(name)
    @automatic_category = true
  end

  def user_can_create_tag?
    if name =~ /\A.*_\((lore)\)\z/ && !creator.is_admin?
      errors.add(:base, "Can not create #{$1} tags unless admin")
      errors.add(:name, "is invalid")
      return false
    end
    true
  end

  def validate_deprecation_requires_wiki_page
    errors.add(:is_deprecated, "cannot be set without a wiki page") if wiki_page.blank?
  end

  def lock_when_deprecated
    self.is_locked = true
  end

  include(CountMethods)
  include(CategoryMethods)
  include(RelationMethods)
  include(FollowerMethods)
  extend(NameMethods)
  extend(SearchMethods)

  def serializable_hash(*)
    super.merge(related_tags: related_tag_array.map { |r| { tag: r[0], count: r[1].to_i } })
  end

  def empty?
    post_count <= 0
  end

  def is_dnp?
    avoid_posting&.enforced? || false
  end

  def self.available_includes
    %i[artist antecedent_alias wiki_page]
  end
end
