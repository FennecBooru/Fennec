# frozen_string_literal: true

# These still had names from before their tables or columns were renamed
class RenameOldForeignKeys < ActiveRecord::Migration[8.1]
  NAMES = [
    [:bans, "fk_rails_2234692cb1", "fk_rails_7e7295a4fe"],
    [:edit_histories, "fk_rails_92d53c2439", "fk_rails_7154af3ea7"],
    [:favorites, "fk_rails_a7668ef613", "fk_rails_d15744e438"],
    [:favorites, "fk_rails_d20e53bb68", "fk_rails_dcaf44a136"],
    [:user_feedbacks, "fk_rails_9329a36823", "fk_rails_b7a911d899"],
  ].freeze

  def up
    NAMES.each { |table, old, new| rename_constraint(table, old, new) }
  end

  def down
    NAMES.each { |table, old, new| rename_constraint(table, new, old) }
  end
end
