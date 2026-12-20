# frozen_string_literal: true

class DropIsDeletionFromPostFlags < ActiveRecord::Migration[8.1]
  requires_fix(256)

  def up
    # something could have been deleted by the old code after the fixer was run
    if select_value("SELECT 1 FROM post_flags WHERE is_deletion AND id NOT IN (SELECT source_post_flag_id FROM post_deletions WHERE source_post_flag_id IS NOT NULL) LIMIT 1")
      raise("Some deletions haven't been copied, run fixes:run[256] again")
    end

    # these would turn into normal flags
    execute("DELETE FROM post_flags WHERE is_deletion")
    remove_index(:post_flags, %i[post_id is_resolved is_deletion])
    remove_column(:post_flags, :is_deletion)
  end

  # the old rows aren't brought back, they're in post_deletions
  def down
    add_column(:post_flags, :is_deletion, :boolean, null: false, default: false)
    add_index(:post_flags, %i[post_id is_resolved is_deletion])
  end
end
