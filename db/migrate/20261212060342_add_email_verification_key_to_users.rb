# frozen_string_literal: true

class AddEmailVerificationKeyToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column(:users, :email_verification_key, :string)
  end
end
