#!/usr/bin/env ruby
# frozen_string_literal: true

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))

YiffSpace::FixTracker.requires_migration!("20261213120937")

# nothing to move once the column is dropped
return unless ApplicationRecord.connection.column_exists?("post_flags", "is_deletion")

# This can be run again, to pick up deletions made by servers that hadn't been restarted yet. The old rows are kept in
# post_flags.
step = ->(name, sql) do
  count = ApplicationRecord.without_timeout { ApplicationRecord.connection.update(sql) }
  puts("#{name}: #{count}")
end

# posts undeleted, or deleted again, by the old code after their deletion was copied
step.call("Marked as undeleted", <<~SQL.squish)
  UPDATE post_deletions SET is_undeleted = TRUE, updated_at = now()
  FROM posts
  WHERE posts.id = post_deletions.post_id AND NOT post_deletions.is_undeleted AND post_deletions.source_post_flag_id IS NOT NULL
    AND (NOT posts.is_deleted OR EXISTS (
      SELECT 1 FROM post_flags WHERE post_flags.post_id = posts.id AND post_flags.is_deletion AND post_flags.id > post_deletions.source_post_flag_id
    ))
SQL

# only the newest deletion of a post that's still deleted is active, is_resolved wasn't reliable
step.call("Copied deletions", <<~SQL.squish)
  INSERT INTO post_deletions (post_id, deleter_id, deleter_ip_addr, reason, is_undeleted, source_post_flag_id, created_at, updated_at)
  SELECT flags.post_id, flags.creator_id, flags.creator_ip_addr, COALESCE(NULLIF(btrim(flags.reason), ''), 'Unknown'),
    NOT (flags.is_newest AND posts.is_deleted AND NOT EXISTS (
      SELECT 1 FROM post_deletions WHERE post_deletions.post_id = posts.id AND NOT post_deletions.is_undeleted
    )),
    flags.id, flags.created_at, flags.updated_at
  FROM (SELECT *, id = max(id) OVER (PARTITION BY post_id) AS is_newest FROM post_flags WHERE is_deletion) AS flags
  JOIN posts ON posts.id = flags.post_id
  WHERE NOT EXISTS (SELECT 1 FROM post_deletions WHERE post_deletions.source_post_flag_id = flags.id)
SQL

# from the first undelete event between a deletion and the post's next one
step.call("Filled in undeleters", <<~SQL.squish)
  UPDATE post_deletions
  SET undeleter_id = matches.creator_id, undeleter_ip_addr = matches.creator_ip_addr, undeleted_at = matches.created_at
  FROM (
    SELECT DISTINCT ON (deletions.id) deletions.id, post_events.creator_id, post_events.creator_ip_addr, post_events.created_at
    FROM (SELECT *, lead(created_at) OVER (PARTITION BY post_id ORDER BY created_at, id) AS next_created_at FROM post_deletions) AS deletions
    JOIN post_events ON post_events.post_id = deletions.post_id AND post_events.action = #{PostEvent.actions[:undeleted]}
      AND post_events.created_at >= deletions.created_at AND post_events.created_at < COALESCE(deletions.next_created_at, 'infinity')
    WHERE deletions.is_undeleted AND deletions.undeleter_id IS NULL
    ORDER BY deletions.id, post_events.created_at, post_events.id
  ) AS matches
  WHERE matches.id = post_deletions.id
SQL

# these were never resolved when removed
step.call("Resolved old flags", <<~SQL.squish)
  UPDATE post_flags SET is_resolved = TRUE
  FROM posts
  WHERE posts.id = post_flags.post_id AND NOT post_flags.is_deletion AND NOT post_flags.is_resolved AND NOT posts.is_flagged
SQL

# deletions were included in the deleter's flags
step.call("Recounted flags", <<~SQL.squish)
  UPDATE users SET post_flag_count = counts.count
  FROM (SELECT creator_id, count(*) FILTER (WHERE NOT is_deletion) AS count FROM post_flags GROUP BY creator_id) AS counts
  WHERE users.id = counts.creator_id AND users.post_flag_count <> counts.count
SQL

# undeleted posts could still be found by who deleted them
unless DocumentStore.sql_search?
  Post.not_deleted.where(id: PostDeletion.select(:post_id)).in_batches do |batch|
    updates = batch.ids.map { |id| { update: { _id: id, data: { doc: { deleter: nil, del_reason: nil } } } } }
    Post.document_store.client.bulk({ index: Post.document_store.index_name, body: updates })
  end
end
