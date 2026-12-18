# frozen_string_literal: true

class AddLastBumpedAtToForumTopics < ActiveRecord::Migration[8.1]
  def change
    ForumTopic.without_timeout do
      add_column(:forum_topics, :last_bumped_at, :datetime, default: -> { "CURRENT_TIMESTAMP" }, null: false)
      up_only { execute("UPDATE forum_topics SET last_bumped_at = last_post_created_at") }
      add_index(:forum_topics, %i[is_sticky last_bumped_at])
      add_index(:forum_topics, :last_bumped_at)
    end
  end
end
