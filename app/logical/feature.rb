# frozen_string_literal: true

# Site features that can be turned off in the admin config, each backed by an enable_* admin config option.
# staff_access: features stay usable by staff while off, for ones other things are managed through.
# The OWNED_KINDS are the parts of shared things that belong to the feature, which are left out while it's off.
module Feature
  # metatags: ignored in searches, and refused by anything that changes the matched posts. can also be a single value, like order:note
  # post_attributes, user_attributes: left out of the api and database exports
  # models: can't be reported, and their dtext links and edit histories aren't listed
  # exports: not generated or listed
  OWNED_KINDS = %i[metatags post_attributes user_attributes models exports stats throttles].freeze
  Definition = Struct.new(:name, :column, :staff_access, :owned)

  @definitions = {}

  def self.define(name, column: :"enable_#{name}", staff_access: false, **owned)
    owned.assert_valid_keys(*OWNED_KINDS)
    raise(ArgumentError, "Feature already defined: #{name}") if @definitions.key?(name)
    @definitions[name] = Definition.new(name, column, staff_access, owned)
  end

  def self.find(name)
    @definitions.fetch(name.to_sym) { raise(ArgumentError, "Unknown feature: #{name}") }
  end

  def self.definitions
    @definitions.values
  end

  def self.enabled?(name)
    AdminConfig.public_send(:"#{find(name).column}?")
  end

  # everything of one kind that belongs to features that are off, like disabled(:metatags)
  def self.disabled(kind)
    raise(ArgumentError, "Unknown kind: #{kind}") unless OWNED_KINDS.include?(kind)
    definitions.select { |feature| feature.owned.key?(kind) && !enabled?(feature.name) }.flat_map { |feature| feature.owned[kind] }
  end

  # enabled, or off but still usable by staff
  def self.available?(name, user)
    enabled?(name) || (find(name).staff_access && user.is_staff?)
  end

  define(:api_key_usage_tracking)
  define(:api_keys)
  define(
    :audio_tracks,
    metatags:        %w[pending_audio audiocount order:audiocount order:audiocount_asc order:audiocount_desc],
    post_attributes: %i[audio_tracks],
  )
  define(:automod)
  # avoid posting entries and linked uploaders are managed through artists
  define(
    :artist_pages,
    staff_access:    true,
    user_attributes: %i[artist_version_count],
    models:          %w[Artist],
    exports:         %w[artists artist_versions],
    throttles:       %i[artist_edit],
  )
  define(:avoid_posting)
  define(:character_groups, post_attributes: %i[character_groups ungrouped_tags])
  define(:character_pages, models: %w[Character], throttles: %i[character_edit])
  define(
    :comments,
    metatags:        %w[
      commenter comm comment_count
      order:comment order:comment_asc order:comm order:comm_asc order:comment_bumped order:comment_bumped_asc
      order:comment_count order:comment_count_asc order:comment_count_desc
    ],
    post_attributes: %i[comment_count last_commented_at last_comment_bumped_at],
    user_attributes: %i[comment_count],
    models:          %w[Comment],
    stats:           %w[total_comments active_comments hidden_comments deleted_comments average_comments_per_day],
    throttles:       %i[comment comment_vote],
  )
  define(:db_exports)
  define(:discord)
  define(
    :favorites,
    metatags:        %w[fav favoritedby favcount order:favcount order:favcount_desc order:favcount_asc],
    post_attributes: %i[fav_count is_favorited],
    user_attributes: %i[favorite_count favorite_limit],
    stats:           %w[total_favorites],
  )
  define(
    :forums,
    user_attributes: %i[forum_post_count],
    models:          %w[ForumPost],
    stats:           %w[total_forum_topics total_forum_posts average_posts_per_topic average_forum_posts_per_day],
    throttles:       %i[forum_post forum_vote],
  )
  define(:mascots)
  define(
    :notes,
    metatags:        %w[note noter noteupdater notelocked locked:note locked:notes order:note order:note_asc],
    post_attributes: %i[has_notes note_locked is_note_locked last_noted_at],
    user_attributes: %i[note_update_count],
    exports:         %w[notes note_versions],
    stats:           %w[total_notes],
    throttles:       %i[note_edit],
  )
  define(:oauth)
  define(:pool_artists)
  define(
    :pools,
    metatags:        %w[pool inpool],
    post_attributes: %i[pools],
    user_attributes: %i[pool_version_count],
    models:          %w[Pool],
    exports:         %w[pools pool_versions],
    stats:           %w[total_pools average_posts_per_pool],
    throttles:       %i[pool pool_edit pool_post_edit],
  )
  # existing appeals and flags can still be handled, and deletions are flags too
  define(:post_appeals, metatags: %w[status:appealed], throttles: %i[post_appeal])
  define(
    :post_approvals,
    metatags:        %w[approver disapprover disapprovals order:disapprovals order:disapprovals_desc order:disapprovals_asc],
    post_attributes: %i[approver_id approver_name],
  )
  define(:post_flags, throttles: %i[post_flag])
  define(:post_replacements, metatags: %w[pending_replacements], models: %w[PostReplacement])
  define(
    :post_sets,
    metatags:  %w[set],
    models:    %w[PostSet],
    stats:     %w[public_sets private_sets total_sets average_posts_per_set],
    throttles: %i[post_set_create],
  )
  # when off new posts are saved as questionable, so they're filtered if ratings are turned back on
  define(
    :ratings,
    metatags:        %w[rating ratinglocked locked:rating],
    post_attributes: %i[rating rating_changed rating_locked is_rating_locked],
    stats:           %w[safe_posts questionable_posts explicit_posts],
  )
  define(:recommendations)
  define(:replacement_approvals)
  define(:reports)
  define(:rules)
  define(:search_tracking)
  # only covers making new requests, staff handle the existing ones
  define(:tag_change_requests, staff_access: true, throttles: %i[suggest_tag])
  define(:tag_following, user_attributes: %i[followed_tags_list])
  define(:takedowns)
  # staff handle existing tickets and the ones created automatically, like spam reports
  define(:tickets, staff_access: true, throttles: %i[ticket])
  define(:upload_whitelist)
  define(:uploader_verification, metatags: %w[artverified])
  # only covers messages between members, see User#can_private_message?
  define(:user_private_messages)
  define(:user_feedback, user_attributes: %i[positive_feedback_count neutral_feedback_count negative_feedback_count])
  define(:view_tracking)
  # the static and help pages are wiki pages, staff still need to edit them
  define(
    :wiki,
    staff_access:    true,
    user_attributes: %i[wiki_page_version_count],
    models:          %w[WikiPage],
    exports:         %w[wiki_pages wiki_page_versions],
    throttles:       %i[wiki_edit],
  )
end
