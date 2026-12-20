# frozen_string_literal: true

FactoryBot.define do
  factory(:post_deletion) do
    deleter(factory: %i[janitor_user])
    post(factory: %i[post], is_deleted: true)
    reason { "test" }
  end
end
