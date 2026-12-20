# frozen_string_literal: true

class PostSet < ApplicationRecord
  array_attribute(:post_ids, parse: %r{(?:https?://#{Regexp.escape(Fennec.config.domain)}/posts/)?(\d+)}i, cast: :to_i)

  has_many(:post_set_maintainers, dependent: :destroy)
  has_many(:maintainers, class_name: "User", through: :post_set_maintainers, source: :user)
  has_many(:approved_maintainers, -> { where("post_set_maintainers.status": "approved") }, class_name: "User", through: :post_set_maintainers, source: :user)
  has_many(:versions, -> { order(id: :asc) }, class_name: "PostSetVersion", dependent: :destroy)
  belongs_to_user(:creator, ip: true, clones: :updater, counter_cache: "set_count")
  belongs_to_user(:updater, ip: true)
  resolvable(:destroyer)

  # Maintainer membership isn't reverted here - PostSetMaintainer rows carry their own
  # invite/approve/block lifecycle and notifications, so undoing a set version only restores
  # the set's own fields, not who maintains it.
  revertible do |version|
    self.post_ids = version.post_ids
    self.name = version.name
    self.shortname = version.shortname
    self.description = version.description
    self.is_public = version.is_public
    self.transfer_on_delete = version.transfer_on_delete
  end

  before_validation(:normalize_shortname)
  validates(:name, length: { minimum: 3, maximum: 100, message: "must be between three and one hundred characters long" })
  validates(:name, :shortname, uniqueness: { case_sensitive: false, message: "is already taken" }, if: :if_names_changed?)
  validates(:shortname, length: { minimum: 3, maximum: 50, message: "must be between three and fifty characters long" })
  validates(:shortname, format: { with: /\A\w+\z/, message: "must only contain numbers, lowercase letters, and underscores" })
  validates(:shortname, format: { with: /\A\d*[a-z_]\w*\z/, message: "must contain at least one lowercase letter or underscore" })
  validates(:description, length: { maximum: -> { AdminConfig.instance.pool_description_max_size } })
  validate(:validate_number_of_posts)
  validate(:can_make_public, if: :is_public_changed?)
  validate(:user_not_limited, on: :create)
  validate(:can_create_new_set_limit, on: :create)

  before_save(:update_post_count)
  after_create(:synchronize!)
  after_update(:send_maintainer_public_private_messages)
  # prepended so it runs before the maintainers are destroyed
  before_destroy(:send_maintainer_destroy_private_messages, prepend: true)
  after_save(:synchronize, if: :saved_change_to_post_ids?)
  after_save(:resync_set_visibility, if: :saved_change_to_is_public?)
  after_save(:create_version)

  attr_accessor(:skip_sync)

  scope(:owned_by, ->(user) { where(creator_id: u2id(user)) })

  modactions(:set)
    .add(:change_visibility, :updater, on: :update, unless: -> { is_owner?(updater) }, if: -> { saved_change_to_is_public? }) { { user_id: creator_id, is_public: is_public } }
    .add(:update, :updater, on: :update, unless: -> { is_owner?(updater) }, if: -> { saved_change_to_watched_attributes? }) { { user_id: creator_id } }
    .add(:delete, :destroyer, on: :destroy, unless: -> { is_owner?(destroyer) }) { { user_id: creator_id } }

  def self.name_to_id(name)
    if name =~ /\A\d+\z/
      name.to_i
    else
      PostSet.where("lower(shortname) = ?", name.downcase.tr(" ", "_")).pick(:id).to_i
    end
  end

  def self.visible(user)
    return where(is_public: true) if user.nil?
    return all if user.is_moderator?
    where(is_public: true).or(where(creator_id: user.id))
  end

  def self.active_maintainer(user)
    joins(:post_set_maintainers).where(post_set_maintainers: { status: "approved", user_id: user.id })
  end

  def if_names_changed?
    name_changed? || shortname_changed?
  end

  def saved_change_to_watched_attributes?
    saved_change_to_name? || saved_change_to_shortname? || saved_change_to_description? || saved_change_to_transfer_on_delete?
  end

  def saved_change_to_versioned_attributes?
    saved_change_to_watched_attributes? || saved_change_to_is_public? || saved_change_to_post_ids?
  end

  def create_version
    return unless saved_change_to_versioned_attributes?
    PostSetVersion.queue(self, updater)
  end

  module ValidationMethods
    def normalize_shortname
      if shortname_changed?
        shortname.downcase!
      end
    end

    def send_maintainer_public_private_messages
      return unless saved_change_to_is_public?
      limiter = RateLimiter.new("set.public.#{id}", limit: 1, period: 24.hours)
      return if limiter.throttled?
      limiter.hit!
      routes = Rails.application.routes.url_helpers
      if is_public
        PostSetMaintainer.approved.where(post_set_id: id).find_each do |maintainer|
          PrivateMessage.create_automated(to_id: maintainer.user_id, title: "A private set you had maintained was made public again",
                                          body: "The set \"#{name}\":#{routes.post_set_path(self)} by \"#{creator.name}\":#{routes.user_path(creator)} that you previously maintained was made public again. You are now able to view the set and add/remove posts.",
                                          respond_to_id: creator_id)
        end
      else
        PostSetMaintainer.approved.where(post_set_id: id).find_each do |maintainer|
          PrivateMessage.create_automated(to_id: maintainer.user_id, title: "A set you maintain was made private",
                                          body: "The set \"#{name}\":#{routes.post_set_path(self)} by \"#{creator.name}\":#{routes.user_path(creator)} that you maintain was set to private. You will not be able to view, add posts, or remove posts from the set until the owner makes it public again.",
                                          respond_to_id: creator_id)
        end

        PostSetMaintainer.pending.where(post_set_id: id).delete_all
      end
    end

    def send_maintainer_destroy_private_messages
      PostSetMaintainer.approved.where(post_set_id: id).find_each do |maintainer|
        PrivateMessage.create_automated(to_id:         maintainer.user_id,
                                        title:         "A set you maintain was deleted",
                                        body:          "The set #{name} by \"#{creator_name}\":#{Rails.application.routes.url_helpers.user_path(creator)} that you maintain was deleted.",
                                        respond_to_id: creator_id)
      end
    end

    def can_make_public
      if is_public && !creator.is_janitor?
        if creator.is_pending?
          errors.add(:base, "Can't make a set public while account is #{creator.level_string.downcase}")
          return false
        end
        if creator.younger_than(3.days)
          errors.add(:base, "Can't make a set public until your account is at least three days old")
          return false
        end
      end
      true
    end

    def can_create_new_set_limit
      limit = AdminConfig.get_with_bypass(:post_set_limit, creator)
      if PostSet.where(creator_id: creator_id).count >= limit
        errors.add(:base, "You can only create #{limit} sets.")
        return false
      end
      true
    end

    def user_not_limited
      allowed = creator.can_post_set_create_with_reason
      if allowed != true
        errors.add(:base, "User #{User.throttle_reason(allowed)}.")
        false
      end
      true
    end

    def validate_number_of_posts
      post_ids_before = post_ids_before_last_save || post_ids_was
      added = post_ids - post_ids_before
      return if added.empty?
      max = AdminConfig.get_with_bypass(:set_post_limit, updater)
      if post_ids.size > max
        errors.add(:base, "Sets can only have up to #{ActiveSupport::NumberHelper.number_to_delimited(max)} posts each")
        false
      else
        true
      end
    end
  end

  module AccessMethods
    def can_view?(user)
      is_public || is_owner?(user) || user.is_moderator?
    end

    def can_edit_settings?(user)
      is_owner?(user) || user.is_admin?
    end

    def can_edit_posts?(user)
      can_edit_settings?(user) || (is_maintainer?(user) && is_public)
    end

    def is_maintainer?(user)
      return false if user.is_banned?
      post_set_maintainers.where(user_id: user.id, status: "approved").any?
    end

    def is_invited?(user)
      post_set_maintainers.where(user_id: user.id, status: "pending").any?
    end

    def is_blocked?(user)
      post_set_maintainers.where(user_id: user.id, status: "blocked").any?
    end

    def is_owner?(user)
      return false if user.is_banned?
      creator_id == user.id
    end
  end

  module PostMethods
    def contains?(post_id)
      post_ids.include?(post_id)
    end

    def page_number(post_id)
      post_ids.find_index(post_id).to_i + 1
    end

    def add(ids)
      # keeps the order the ids were given in
      real_ids = ids & Post.where(id: ids).pluck(:id)
      self.post_ids = post_ids + (real_ids - post_ids)
    end

    def add!(post, user)
      return if post.nil?
      return if post.id.nil?
      return if contains?(post.id)

      with_lock do
        reload
        self.skip_sync = true
        self.updater = user
        update(post_ids: post_ids + [post.id])
        raise(ActiveRecord::Rollback) unless valid?
        post.add_set!(self, user)
        post.save
      end
    end

    def remove(ids)
      self.post_ids = post_ids - ids
    end

    def remove!(post, user)
      return unless contains?(post.id)

      with_lock do
        reload
        self.skip_sync = true
        self.updater = user
        update(post_ids: post_ids - [post.id])
        raise(ActiveRecord::Rollback) unless valid?
        post.remove_set!(self, user)
        post.save
      end
    end

    def post_count
      post_ids.size
    end

    def first_post?(post_id)
      post_id == post_ids.first
    end

    def last_post?(post_id)
      post_id == post_ids.last
    end

    def previous_post_id(post_id)
      return nil if first_post?(post_id) || !contains?(post_id)

      n = post_ids.index(post_id) - 1
      post_ids[n]
    end

    def next_post_id(post_id)
      return nil if last_post?(post_id) || !contains?(post_id)

      n = post_ids.index(post_id) + 1
      post_ids[n]
    end

    def synchronize
      return if skip_sync == true
      post_ids_before = post_ids_before_last_save || post_ids_was
      added = post_ids - post_ids_before
      removed = post_ids_before - post_ids
      return if added.empty? && removed.empty?

      # Syncing posts can be slow, so it's done in PostSetSyncJob instead of inline here.
      update_columns(is_indexing: true)
      PostSetSyncJob.perform_later(id, updater, added_ids: added, removed_ids: removed)
    end

    def synchronize!
      synchronize
      save if will_save_change_to_post_ids?
    end

    # A post's set membership is stored on the post split by the set's visibility (Post#add_set!),
    # so flipping is_public means every current member needs its id moved from one array to the
    # other - reuse the sync job's add path since Post#add_set! already does that move.
    def resync_set_visibility
      PostSetSyncJob.perform_later(id, updater, added_ids: post_ids)
    end

    def normalize_post_ids
      self.post_ids = post_ids.uniq
    end

    def update_post_count
      normalize_post_ids
      self.post_count = post_ids.size
    end
  end

  module SearchMethods
    def selected_first(current_set_id)
      return all if current_set_id.blank?
      current_set_id = current_set_id.to_i
      reorder(case_order(:id, [nil, current_set_id])).order(:name)
    end

    def where_has_post(post_id)
      where.contains(post_ids: [post_id])
    end

    def where_has_maintainer(user_id)
      joins(:maintainers).where(post_set_maintainers: { user_id: user_id, status: "approved" }).or(for_creator(user_id))
    end

    def query_dsl
      super
        .field(:name)
        .field(:shortname)
        .field(:post_count)
        .field(:is_public)
        .field(:is_indexing)
        .field(:creator_ip_addr)
        .field(:updater_ip_addr)
        .association(:creator)
        .association(:updater)
    end

    def apply_order(params)
      order_with(%w[name shortname post_count], params[:order])
    end
  end

  include(ValidationMethods)
  include(AccessMethods)
  include(PostMethods)
  extend(SearchMethods)

  def self.available_includes
    %i[creator]
  end

  def visible?(user)
    can_view?(user)
  end
end
