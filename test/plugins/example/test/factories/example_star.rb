# frozen_string_literal: true

FactoryBot.define do
  factory(:example_star) do
    creator(factory: %i[user])
    post
    note { "some note" }
  end
end
