# frozen_string_literal: true

class AddSearchOffsetToMascots < ActiveRecord::Migration[8.1]
  def change
    add_column(:mascots, :search_offset, :integer)
  end
end
