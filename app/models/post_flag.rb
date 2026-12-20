# frozen_string_literal: true

class PostFlag < ApplicationRecord
  COOLDOWN_PERIOD = 1.day

  belongs_to_user(:creator, ip: true, clones: :updater, counter_cache: "post_flag_count")
  resolvable(:updater)
  belongs_to(:post)
  # this has to be before the validations as it sets the reason
  before_validation(:update_reason, on: :create)
  with_options(on: :create) do
    validate(:validate_creator_is_not_limited)
    validate(:validate_post)
    validate(:validate_reason)
    validate(:validate_note_required_for_reason)
    validates(:reason, presence: true)
    validates(:note, length: { maximum: -> { AdminConfig.post_flag_note_max_size } })
  end
  before_create(:update_post)
  after_create(:create_post_event)
  after_commit(:index_post)

  scope(:by_users, -> { where.not(creator: User.system) })
  scope(:by_system, -> { where(creator: User.system) })
  scope(:in_cooldown, -> { by_users.where(created_at: COOLDOWN_PERIOD.ago..) })
  scope(:pending, -> { by_users.where(is_resolved: false) })
  scope(:resolved, -> { where(is_resolved: true) })
  scope(:unresolved, -> { where(is_resolved: false) })
  scope(:for_creator, ->(user) { where(creator_id: u2id(user)) })

  attr_accessor(:parent_id, :reason_name)

  openapi_schema do
    field(:creator_id, :integer, "Only included if you created it, or you're Janitor+.", required: false)
  end

  module SearchMethods
    def post_tags_match(query, user)
      where(post_id: Post.tag_match_sql(query, user))
    end

    def query_dsl
      super
        .field(:reason_matches, :reason)
        .field(:note_matches, :note)
        .field(:is_resolved)
        .field(:post_id)
        .field(:ip_addr, :creator_ip_addr)
        .custom(:post_tags_match, ->(q, v, user) { q.post_tags_match(v, user) })
        .custom(:creator_id, method(:creator_id_query).to_proc, type: :integer, multi: true)
        .custom(:creator_name, method(:creator_name_query).to_proc)
        # TODO: We need access control/blocks for associations
        # .association(:creator)
        .association(:post)
    end

    def creator_id_query(q, value, user)
      value = value.to_s.split(",").map(&:to_i)
      return q.where(creator_id: value) if user.is_moderator?
      q.where.not(
        creator_id: value.reject { |user_id| user.can_view_flagger?(user_id) },
      ).where(creator_id: value)
    end

    def creator_name_query(q, value, user)
      id = User.name_to_id(value)
      creator_id_query(q, id.to_s, user)
    end
  end

  extend(SearchMethods)

  def index_post
    post.update_index
  end

  def validate_post
    errors.add(:post, "is locked and cannot be flagged") if post.is_status_locked? && !creator.is_admin?
    errors.add(:post, "is deleted") if post.is_deleted?
  end

  def update_post
    post.update_column(:is_flagged, true) unless post.is_flagged?
  end

  def validate_creator_is_not_limited
    if creator.no_flagging?
      errors.add(:creator, "cannot flag posts")
    end

    return if creator.is_janitor?

    allowed = creator.can_post_flag_with_reason
    if allowed != true
      errors.add(:creator, User.throttle_reason(allowed))
      return false
    end

    flag = post.flags.in_cooldown.last
    if flag.present?
      errors.add(:post, "cannot be flagged more than once every #{COOLDOWN_PERIOD.inspect} (last flagged: #{flag.created_at.to_fs(:long)})")
    end
  end

  def flag_reason
    return if reason_name.blank?
    return @flag_reason if @flag_reason&.name == reason_name
    @flag_reason = PostFlagReason.find_by(name: reason_name)
  end

  def validate_reason
    if flag_reason.nil?
      errors.add(:reason, "is not one of the available choices")
      return
    end

    errors.add(:reason, "cannot be used") unless flag_reason.usable_on?(post, creator)
    return unless flag_reason.require_parent

    if parent_post.blank?
      errors.add(:parent_id, "must exist")
      return false
    end
    errors.add(:parent_id, "cannot be set to the post being flagged") if parent_post.id == post.id
  end

  def validate_note_required_for_reason
    if flag_reason&.require_explanation && note.to_s.strip.blank?
      errors.add(:note, "is required for the selected reason")
    end
  end

  def update_reason
    return if flag_reason.nil?

    if flag_reason.require_parent
      return unless parent_post
      old_parent_id = post.parent_id
      post.update_column(:parent_id, parent_post.id)
      # Fix handling when parent/child is currently inverted. See #258
      if parent_post.parent_id == post.id
        parent_post.update_column(:parent_id, nil)
        post.update_has_children_flag
      end
      # Update parent flags on parent post
      parent_post.update_has_children_flag
      # Update parent flags on old parent post, if it exists
      Post.find(old_parent_id).update_has_children_flag if old_parent_id && parent_post.id != old_parent_id
      self.reason = flag_reason.flag_reason(parent_post.id)
    else
      self.reason = flag_reason.flag_reason
    end
  end

  def parent_post
    @parent_post ||= begin
      Post.where("id = ?", parent_id).first
    rescue StandardError
      nil
    end
  end

  def create_post_event
    PostEvent.add!(post.id, creator, :flag_created, reason: reason, post_flag_id: id)
  end

  def resolve!(user)
    update!(is_resolved: true, updater: user)
  end

  def can_see_note?(user)
    return true if user.is_staff?
    creator_id == user.id
  end

  def self.available_includes
    %i[post]
  end
end
