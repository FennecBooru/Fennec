# frozen_string_literal: true

class AddMergeTagsToArchiveImports < ActiveRecord::Migration[8.1]
  def change
    add_column(:archive_imports, :merge_tags, :boolean, null: false, default: false)
  end
end
