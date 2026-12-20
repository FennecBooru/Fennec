# frozen_string_literal: true

class AddOptionsToArchiveImports < ActiveRecord::Migration[8.1]
  def change
    # the fields of sources from other plugins
    add_column(:archive_imports, :options, :jsonb, null: false, default: {})
  end
end
