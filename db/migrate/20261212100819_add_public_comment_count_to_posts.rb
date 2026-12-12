# frozen_string_literal: true

class AddPublicCommentCountToPosts < ActiveRecord::Migration[8.1]
  def up
    add_column(:posts, :public_comment_count, :integer, null: false, default: 0)
    execute(<<~SQL.squish)
      UPDATE posts SET public_comment_count = counts.count
      FROM (SELECT post_id, COUNT(*) AS count FROM comments WHERE is_hidden = FALSE GROUP BY post_id) counts
      WHERE posts.id = counts.post_id
    SQL
  end

  def down
    remove_column(:posts, :public_comment_count)
  end
end
