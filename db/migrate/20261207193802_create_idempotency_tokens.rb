# frozen_string_literal: true

class CreateIdempotencyTokens < ActiveRecord::Migration[8.1]
  def change
    create_table(:idempotency_tokens) do |t|
      t.user
      t.string(:resource_type, null: false)
      t.string(:token, null: false, index: { unique: true })
      t.datetime(:consumed_at)
      t.datetime(:expires_at, null: false)
      t.timestamps
    end
  end
end
