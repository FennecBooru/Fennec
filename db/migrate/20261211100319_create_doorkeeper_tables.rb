# frozen_string_literal: true

class CreateDoorkeeperTables < ActiveRecord::Migration[8.1]
  def change
    add_column(:admin_config, :enable_oauth, :boolean, default: false, null: false)
    add_column(:admin_config, :oauth_application_limit, :integer, default: 5, null: false)

    create_table(:oauth_applications) do |t|
      t.string(:name, null: false)
      t.string(:uid, null: false, index: { unique: true })
      t.string(:secret, null: false)
      t.text(:redirect_uri, null: false)
      t.text(:scopes, null: false, default: "")
      t.boolean(:confidential, null: false, default: true)
      t.references(:owner, polymorphic: true)
      t.text(:description)
      t.string(:homepage_url)
      t.integer(:minimum_user_level, null: false, default: 0)
      t.timestamps
    end

    create_table(:oauth_access_grants) do |t|
      t.references(:resource_owner, null: false, foreign_key: { to_table: :users })
      t.references(:application, null: false, foreign_key: { to_table: :oauth_applications })
      t.string(:token, null: false, index: { unique: true })
      t.integer(:expires_in, null: false)
      t.text(:redirect_uri, null: false)
      t.text(:scopes, null: false, default: "")
      t.datetime(:revoked_at)
      t.string(:code_challenge)
      t.string(:code_challenge_method)
      t.timestamps
    end

    create_table(:oauth_access_tokens) do |t|
      t.references(:resource_owner, foreign_key: { to_table: :users })
      t.references(:application, null: false, foreign_key: { to_table: :oauth_applications })
      t.string(:token, null: false, index: { unique: true })
      t.string(:refresh_token, index: { unique: true })
      t.integer(:expires_in)
      t.text(:scopes)
      t.datetime(:revoked_at)
      t.string(:previous_refresh_token, null: false, default: "")
      t.datetime(:last_used_at)
      t.timestamps
    end

    create_table(:oauth_openid_requests) do |t| # rubocop:disable Rails/CreateTableWithTimestamps
      t.references(:access_grant, null: false, foreign_key: { to_table: :oauth_access_grants, on_delete: :cascade })
      t.string(:nonce, null: false)
    end
  end
end
