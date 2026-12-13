# frozen_string_literal: true

class ChangeAutomodRuleTargetsToNames < ActiveRecord::Migration[8.1]
  TARGETS = %w[comments forum_posts dmails usernames profile_text].freeze

  def up
    add_column(:automod_rules, :targets, :string, array: true, default: [], null: false)
    TARGETS.each_with_index do |target, index|
      execute("UPDATE automod_rules SET targets = array_append(targets, '#{target}') WHERE apply_to & #{1 << index} <> 0")
    end
    remove_column(:automod_rules, :apply_to)
  end

  def down
    add_column(:automod_rules, :apply_to, :integer, default: 0, null: false)
    TARGETS.each_with_index do |target, index|
      execute("UPDATE automod_rules SET apply_to = apply_to | #{1 << index} WHERE '#{target}' = ANY(targets)")
    end
    remove_column(:automod_rules, :targets)
  end
end
