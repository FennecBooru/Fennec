# frozen_string_literal: true

# Site features that can be turned off in the admin config, each backed by an enable_* column.
# staff_access: features stay usable by staff while off, for ones other things are managed through.
# The OWNED_KINDS are the parts of shared things that belong to the feature, which are left out while it's off.
module Feature
  # metatags: ignored in searches, and refused by anything that changes the matched posts
  # post_attributes, user_attributes: left out of the api and database exports
  # models: can't be reported, and their dtext links aren't listed
  # exports: not generated or listed
  OWNED_KINDS = %i[metatags post_attributes user_attributes models exports stats throttles].freeze
  Definition = Struct.new(:name, :column, :staff_access, :owned)

  @definitions = {}

  def self.define(name, column: :"enable_#{name}", staff_access: false, **owned)
    owned.assert_valid_keys(*OWNED_KINDS)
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
  # avoid posting entries and linked uploaders are managed through artists
  define(:artist_pages, staff_access: true)
  define(:avoid_posting)
  define(:character_groups)
  define(:character_pages)
  define(:comments)
  define(:db_exports)
  define(:discord)
  define(:forums)
  define(:mascots)
  define(:notes)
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
  define(:post_appeals)
  define(:post_approvals)
  define(:post_flags)
  define(:post_sets)
  # when off new posts are saved as questionable, so they're filtered if ratings are turned back on
  define(:ratings)
  define(:recommendations)
  define(:replacement_approvals)
  define(:reports)
  define(:rules)
  define(:search_tracking)
  define(:tag_following)
  define(:takedowns)
  # staff handle existing tickets and the ones created automatically, like spam reports
  define(:tickets, staff_access: true)
  define(:upload_whitelist)
  define(:uploader_verification)
  define(:user_feedback)
  define(:view_tracking)
  # the static and help pages are wiki pages, staff still need to edit them
  define(:wiki, staff_access: true)
end
