# frozen_string_literal: true

class ElasticPostQueryBuilder < ElasticQueryBuilder
  RANK_SCRIPT = "Math.log(doc['score'].value) / params.log3 + (doc['created_at'].value.millis / 1000 - params.date2024_05_18) / 35000"
  # the same as RANK_SCRIPT, including its integer division
  RANK_SQL = "(LN(posts.score) / LN(3) + (((EXTRACT(EPOCH FROM date_trunc('milliseconds', posts.created_at)) * 1000)::bigint / 1000 - 1715990400000) / 35000))"

  LOCK_TYPE_TO_INDEX_FIELD = {
    rating: :rating_locked,
    note:   :note_locked,
    status: :status_locked,
  }.freeze

  # query may be a raw tags string, or an already-parsed TagQuery - the latter is how a ()
  # group's subquery (already a TagQuery, produced by TagQuery#add_bool_group) gets turned into
  # its own nested query in #group_bool_query, without re-parsing it from a string.
  def initialize(query, user, resolve_aliases: true, free_tags_count: 0, enable_safe_mode: user.enable_safe_mode?, always_show_deleted: false)
    query = TagQuery.new(query, user, resolve_aliases: resolve_aliases, free_tags_count: free_tags_count) unless query.is_a?(TagQuery)
    # These must be set before super, not after - super's ElasticQueryBuilder#initialize calls
    # #build itself, which reads both via hide_deleted_posts?/etc, so assigning them afterward
    # was a no-op (always_show_deleted/enable_safe_mode had no effect on the built query).
    @enable_safe_mode = enable_safe_mode
    @always_show_deleted = always_show_deleted
    super(query, user)
  end

  def model_class
    Post
  end

  def add_tag_string_search_relation(tags)
    must.concat(tags[:must].map { |x| { term: { tags: x } } })
    must_not.concat(tags[:must_not].map { |x| { term: { tags: x } } })
    should.concat(tags[:should].map { |x| { term: { tags: x } } })
  end

  # {a b c}: all given tags must be members of the same character_groups entry.
  def add_character_group_search_relation(tag_groups)
    must.concat(tag_groups[:must].map { |names| character_group_nested_query(names) })
    must_not.concat(tag_groups[:must_not].map { |names| character_group_nested_query(names) })
  end

  def character_group_nested_query(names)
    {
      nested: {
        path:  "character_groups",
        query: {
          bool: {
            must: names.map { |name| { term: { "character_groups.tags": name } } },
          },
        },
      },
    }
  end

  # (a b c) / -(a b c) / ~(a b c): builds each group's subquery into its own nested bool
  # clause (must/must_not/should placed the same way a bare term would be), so the group is
  # satisfied (or excluded, or optional) as a single unit rather than flattening its terms into
  # the outer query.
  def add_group_search_relation(groups)
    must.concat(groups[:must].map { |subquery| group_bool_query(subquery) })
    must_not.concat(groups[:must_not].map { |subquery| group_bool_query(subquery) })
    should.concat(groups[:should].map { |subquery| group_bool_query(subquery) })
  end

  def group_bool_query(subquery)
    builder = ElasticPostQueryBuilder.new(subquery, user, enable_safe_mode: false, always_show_deleted: true)
    bool = { must: builder.must, must_not: builder.must_not, should: builder.should }
    bool[:minimum_should_match] = 1 if builder.should.any?
    { bool: bool }
  end

  def hide_deleted_posts?
    return false if @always_show_deleted
    return false if q[:status].in?(%w[deleted active any all modqueue appealed])
    return false if q[:status_must_not].in?(%w[deleted active any all])
    true
  end

  def hide_unlisted_posts?
    return false if @always_show_deleted
    return false if q[:status].in?(%w[unlisted any all])
    return false if q[:status_must_not] == "unlisted"
    return false if q[:post_id].present?
    true
  end

  def hide_in_progress_posts?
    return false if @always_show_deleted
    return false if q[:status].in?(%w[in_progress any all])
    return false if q[:status_must_not] == "in_progress"
    return false if q[:post_id].present?
    true
  end

  def modqueue_relations
    keys = %i[pending flagged appealed]
    keys << :has_pending_audio if Feature.enabled?(:audio_tracks)
    keys << :has_pending_replacements if Feature.enabled?(:post_replacements)
    keys.map { |key| { term: { key => true } } }
  end

  def build
    if @enable_safe_mode && Feature.enabled?(:ratings)
      must.push({ term: { rating: "s" } })
    end

    add_array_range_relation(:post_id, :id)
    add_array_range_relation(:mpixels, :mpixels)
    add_array_range_relation(:ratio, :aspect_ratio)
    add_array_range_relation(:width, :width)
    add_array_range_relation(:height, :height)
    add_array_range_relation(:duration, :duration)
    add_array_range_relation(:score, :score)
    add_array_range_relation(:fav_count, :fav_count)
    add_array_range_relation(:framecount, :framecount)
    add_array_range_relation(:views, :views)
    add_array_range_relation(:filesize, :file_size)
    add_array_range_relation(:change_seq, :change_seq)
    add_array_range_relation(:date, :created_at)
    add_array_range_relation(:age, :created_at)

    TagCategory.categories.each do |category|
      add_tag_category_count_relation(:"#{category.name}_tag_count", category.id)
    end

    add_array_range_relation(:post_tag_count, :tag_count)
    add_array_range_relation(:disapproval_count, :disapproval_count)

    TagQuery::COUNT_METATAGS.map(&:to_sym).each do |column|
      if q[column]
        relation = range_relation(q[column], column)
        must.push(relation) if relation
      end
    end

    if q[:md5]
      must.push(match_any(*q[:md5].map { |m| { term: { md5: m } } }))
    end

    if q[:status] == "pending"
      must.push({ term: { pending: true } })
    elsif q[:status] == "flagged"
      must.push({ term: { flagged: true } })
    elsif q[:status] == "appealed"
      must.push({ term: { appealed: true } })
    elsif q[:status] == "modqueue"
      must.push(match_any(*modqueue_relations))
    elsif q[:status] == "deleted"
      must.push({ term: { deleted: true } })
    elsif q[:status] == "unlisted"
      must.push({ term: { unlisted: true } })
    elsif q[:status] == "in_progress"
      must.push({ term: { in_progress: true } })
    elsif q[:status] == "active"
      must.push({ term: { pending: false } },
                { term: { deleted: false } },
                { term: { flagged: false } })
    elsif %w[all any].include?(q[:status])
      # do nothing
    elsif q[:status_must_not] == "pending"
      must_not.push({ term: { pending: true } })
    elsif q[:status_must_not] == "flagged"
      must_not.push({ term: { flagged: true } })
    elsif q[:status_must_not] == "appealed"
      must_not.push({ term: { appealed: true } })
    elsif q[:status_must_not] == "modqueue"
      must_not.push(match_any(*modqueue_relations))
    elsif q[:status_must_not] == "deleted"
      must_not.push({ term: { deleted: true } })
    elsif q[:status_must_not] == "unlisted"
      must_not.push({ term: { unlisted: true } })
    elsif q[:status_must_not] == "in_progress"
      must_not.push({ term: { in_progress: true } })
    elsif q[:status_must_not] == "active"
      must.push(match_any({ term: { pending: true } }, { term: { deleted: true } }, { term: { flagged: true } }))
    end

    if hide_deleted_posts?
      must.push({ term: { deleted: false } })
    end

    if hide_unlisted_posts?
      must.push({ term: { unlisted: false } })
    end

    if hide_in_progress_posts?
      must.push({ term: { in_progress: false } })
    end

    add_array_relation(:uploader_ids, :uploader)
    add_array_relation(:approver_ids, :approver, any_none_key: :approver)
    add_array_relation(:commenter_ids, :commenters, any_none_key: :commenter)
    add_array_relation(:disapprover_ids, :disapprovers, any_none_key: :disapprover)
    add_array_relation(:noter_ids, :noters, any_none_key: :noter)
    add_array_relation(:note_updater_ids, :noters) # Broken, index field missing
    add_array_relation(:pool_ids, :pools, any_none_key: :pool)
    add_array_relation(:set_ids, :sets)
    add_array_relation(:fav_ids, :faves)
    add_array_relation(:parent_ids, :parent, any_none_key: :parent)

    add_array_relation(:rating, :rating)
    add_array_relation(:filetype, :file_ext)
    add_array_relation(:delreason, :del_reason, action: :wildcard)
    add_array_relation(:flagger_ids, :flaggers, any_none_key: :flagger)
    add_array_relation(:flagreason, :flag_reasons, action: :wildcard)
    add_array_relation(:flagnote, :flag_notes, action: :match_phrase_prefix)
    add_array_range_relation(:flagged, :flagged_at)
    add_array_relation(:description, :description, action: :match_phrase_prefix)
    add_array_relation(:note, :notes, action: :match_phrase_prefix)
    add_array_relation(:sources, :source, any_none_key: :source, action: :wildcard, cast: :downcase)
    add_array_relation(:qtag, :qtags, any_none_key: :qtags)
    add_array_relation(:deleter, :deleter)
    add_array_relation(:upvote, :upvotes)
    add_array_relation(:downvote, :downvotes)

    q[:voted]&.each do |voter_id|
      must.push(match_any({ term: { upvotes: voter_id } }, { term: { downvotes: voter_id } }))
    end

    q[:voted_must_not]&.each do |voter_id|
      must_not.push({ term: { upvotes: voter_id } }, { term: { downvotes: voter_id } })
    end

    q[:voted_should]&.each do |voter_id|
      should.push({ term: { upvotes: voter_id } }, { term: { downvotes: voter_id } })
    end

    if q[:child] == "none"
      must.push({ term: { has_children: false } })
    elsif q[:child] == "any"
      must.push({ term: { has_children: true } })
    end

    q[:locked]&.each do |lock_type|
      must.push({ term: { LOCK_TYPE_TO_INDEX_FIELD.fetch(lock_type, "missing") => true } })
    end

    q[:locked_must_not]&.each do |lock_type|
      must.push({ term: { LOCK_TYPE_TO_INDEX_FIELD.fetch(lock_type, "missing") => false } })
    end

    q[:locked_should]&.each do |lock_type|
      should.push({ term: { LOCK_TYPE_TO_INDEX_FIELD.fetch(lock_type, "missing") => true } })
    end

    add_boolean_exists_relation(:hassource, :source)
    add_boolean_exists_relation(:hasdescription, :description)
    add_boolean_exists_relation(:ischild, :parent)
    add_boolean_exists_relation(:isparent, :children)
    add_boolean_exists_relation(:inpool, :pools)
    add_boolean_relation(:pending_replacements, :has_pending_replacements)
    add_boolean_relation(:pending_audio, :has_pending_audio)
    add_boolean_relation(:artverified, :artverified)

    add_tag_string_search_relation(q[:tags])
    add_character_group_search_relation(q[:tag_groups])
    add_group_search_relation(q[:groups])
    %i[must must_not should].each { |type| send(type).concat(q[:plugin_metatags][type]) }

    case q[:order]
    when "id", "id_asc"
      order.push({ id: :asc })

    when "id_desc"
      order.push({ id: :desc })

    when "change", "change_desc"
      order.push({ change_seq: :desc })

    when "change_asc"
      order.push({ change_seq: :asc })

    when "md5"
      order.push({ md5: :desc })

    when "md5_asc"
      order.push({ md5: :asc })

    when "score", "score_desc"
      order.push({ score: :desc }, { id: :desc })

    when "score_asc"
      order.push({ score: :asc }, { id: :asc })

    when "duration", "duration_desc"
      order.push({ duration: :desc }, { id: :desc })

    when "duration_asc"
      order.push({ duration: :asc }, { id: :asc })

    when "framecount", "framecount_desc"
      order.push({ framecount: :desc }, { id: :desc })

    when "framecount_asc"
      order.push({ framecount: :asc }, { id: :asc })

    when "views", "views_desc"
      order.push({ views: :desc }, { id: :desc })

    when "views_asc"
      order.push({ views: :asc }, { id: :asc })

    when "favcount", "favcount_desc"
      order.push({ fav_count: :desc }, { id: :desc })

    when "favcount_asc"
      order.push({ fav_count: :asc }, { id: :asc })

    when "created_at", "created_at_desc"
      order.push({ created_at: :desc })

    when "created_at_asc"
      order.push({ created_at: :asc })

    when "updated", "updated_desc"
      order.push({ updated_at: :desc }, { id: :desc })

    when "updated_asc"
      order.push({ updated_at: :asc }, { id: :asc })

    when "comment", "comm"
      order.push({ commented_at: { order: :desc, missing: :_last } })
      order.push({ id: :desc })

    when "comment_bumped"
      must.push({ exists: { field: "comment_bumped_at" } })
      order.push({ comment_bumped_at: { order: :desc, missing: :_last } })
      order.push({ id: :desc })

    when "comment_bumped_asc"
      must.push({ exists: { field: "comment_bumped_at" } })
      order.push({ comment_bumped_at: { order: :asc, missing: :_last } })
      order.push({ id: :desc })

    when "comment_asc", "comm_asc"
      order.push({ commented_at: { order: :asc, missing: :_last } })
      order.push({ id: :asc })

    when "note"
      order.push({ noted_at: { order: :desc, missing: :_last } })

    when "note_asc"
      order.push({ noted_at: { order: :asc, missing: :_first } })

    when "deleted", "deleted_desc"
      order.push({ deleted_at: { order: :desc, missing: :_last } }, { id: :desc })

    when "deleted_asc"
      order.push({ deleted_at: { order: :asc, missing: :_last } }, { id: :asc })

    when "flagged"
      order.push({ flagged_at: { order: :desc, missing: :_last } }, { id: :desc })

    when "flagged_asc"
      order.push({ flagged_at: { order: :asc, missing: :_last } }, { id: :asc })

    when "mpixels", "mpixels_desc"
      order.push({ mpixels: :desc })

    when "mpixels_asc"
      order.push({ mpixels: :asc })

    when "portrait"
      order.push({ aspect_ratio: :asc })

    when "landscape"
      order.push({ aspect_ratio: :desc })

    when "filesize", "filesize_desc"
      order.push({ file_size: :desc })

    when "filesize_asc"
      order.push({ file_size: :asc })

    when /\A(?<column>#{TagQuery::COUNT_METATAGS.join('|')})(_(?<direction>asc|desc))?\z/i
      column = Regexp.last_match[:column]
      direction = Regexp.last_match[:direction] || "desc"
      order.push({ column => direction }, { id: direction })

    when "tagcount", "tagcount_desc"
      order.push({ tag_count: :desc })

    when "tagcount_asc"
      order.push({ tag_count: :asc })

    when /(#{TagCategory.short_name_regex})tags(?:\Z|_desc)/
      order.push(tag_category_count_order(TagCategory.short_name_mapping[$1], :desc))

    when /(#{TagCategory.short_name_regex})tags_asc/
      order.push(tag_category_count_order(TagCategory.short_name_mapping[$1], :asc))

    when "disapprovals", "disapprovals_desc"
      if user.can_approve_posts?
        order.push({ disapproval_count: { order: :desc, missing: :_last } })
      end

    when "disapprovals_asc"
      if user.can_approve_posts?
        order.push({ disapproval_count: { order: :asc, missing: :_last } })
      end

    when "rank"
      @function_score = {
        script_score: {
          script: {
            params: { log3: Math.log(3), date2024_05_18: 1_715_990_400_000 }, # rubocop:disable Naming/VariableNumber
            source: RANK_SCRIPT,
          },
        },
      }
      must.push({ range: { score: { gt: 0 } } })
      must.push({ range: { created_at: { gte: 2.days.ago } } })
      order.push({ _score: :desc })

    when "random"
      if q[:random_seed].present?
        @function_score = {
          random_score: { seed: q[:random_seed], field: "id" },
          boost_mode:   :replace,
        }
      else
        @function_score = {
          random_score: {},
          boost_mode:   :replace,
        }
      end

      order.push({ _score: :desc })

    else
      order.push(PostMetatag.order_clause(q[:order]) || { id: :desc })
    end

    # without this ties come back in whatever order the index has them, which can change between
    # requests and can't be matched when searching with sql
    unless order.any? { |o| o.keys.first.to_s.in?(%w[id _score]) }
      sort = order.first.values.first
      sort = sort[:order] if sort.is_a?(Hash)
      order.push({ id: sort.to_s == "asc" ? :asc : :desc })
    end

    if !user.is_staff? && Security::Lockdown.hide_pending_posts_for > 0
      should = [
        {
          range: {
            created_at: {
              lte: Security::Lockdown.hide_pending_posts_for.hours.ago,
            },
          },
        },
        {
          term: {
            pending: false,
          },
        },
      ]

      unless user.id.nil?
        should.push({
          term: {
            uploader: user.id,
          },
        })
      end

      must.push({
        bool: {
          should:               should,
          minimum_should_match: 1,
        },
      })
    end
  end

  # posts only have a key for categories they have tags in, so a missing key counts as 0
  def add_tag_category_count_relation(key, category_id)
    field = "tag_category_counts.#{category_id}"
    relation = ->(range) do
      query = range_relation(range, field)
      next query unless query && range_includes_zero?(range)
      match_any(query, match_none({ exists: { field: field } }))
    end

    must.concat(q[key].map(&relation)) if q[key]
    must_not.concat(q[:"#{key}_must_not"].map(&relation)) if q[:"#{key}_must_not"]
    should.concat(q[:"#{key}_should"].map(&relation)) if q[:"#{key}_should"]
  end

  def range_includes_zero?(range)
    case range[0]
    when :eq then range[1] == 0
    when :gt then range[1] < 0
    when :gte then range[1] <= 0
    when :lt then range[1] > 0
    when :lte then range[1] >= 0
    when :in then range[1].include?(0)
    when :between then 0.between?(range[1], range[2])
    else false
    end
  end

  # unmapped_type covers categories no post has been indexed with yet
  def tag_category_count_order(category_name, direction)
    { "tag_category_counts.#{TagCategory.get(category_name).id}" => { order: direction, missing: 0, unmapped_type: "integer" } }
  end
end
