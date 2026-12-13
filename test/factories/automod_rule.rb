# frozen_string_literal: true

FactoryBot.define do
  factory(:automod_rule) do
    creator(factory: %i[admin_user])
    sequence(:name) { |n| "rule_#{n}" }
    description { "Some description" }
    regex { "forbidden[\\s_]+word" }
    targets { %w[comments] }
  end
end
