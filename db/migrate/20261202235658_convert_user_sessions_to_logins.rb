# frozen_string_literal: true

# Old rows duplicated user_events and can't become logins, so they're dropped, which logs everyone out
class ConvertUserSessionsToLogins < ActiveRecord::Migration[8.1]
  def up
    remove_foreign_key(:user_events, :user_sessions)
    change_column_null(:user_events, :user_session_id, true)
    execute("UPDATE user_events SET user_session_id = NULL")
    execute("DELETE FROM user_sessions")
    add_foreign_key(:user_events, :user_sessions, on_delete: :nullify)

    remove_index(:user_sessions, :session_id)
    remove_column(:user_sessions, :session_id)
    rename_column(:user_sessions, :ip_addr, :created_ip)
    change_table(:user_sessions) do |t|
      t.references(:user, null: false, foreign_key: { on_delete: :cascade })
      t.string(:secret_digest, null: false)
      t.boolean(:remember, null: false, default: false)
      t.inet(:last_ip, null: false)
      t.datetime(:last_seen_at, null: false)
      t.datetime(:expires_at, null: false)
      t.datetime(:revoked_at)
      t.string(:revoked_reason)
    end
    add_index(:user_sessions, :last_ip)
    add_index(:user_sessions, :expires_at)
  end

  def down
    remove_foreign_key(:user_events, :user_sessions)
    execute("UPDATE user_events SET user_session_id = NULL")
    execute("DELETE FROM user_sessions")

    remove_index(:user_sessions, :expires_at)
    remove_index(:user_sessions, :last_ip)
    change_table(:user_sessions) do |t|
      t.remove_references(:user, null: false, foreign_key: { on_delete: :cascade })
      t.remove(:secret_digest, :remember, :last_ip, :last_seen_at, :expires_at, :revoked_at, :revoked_reason)
    end
    rename_column(:user_sessions, :created_ip, :ip_addr)
    add_column(:user_sessions, :session_id, :string)
    add_index(:user_sessions, :session_id)

    # one row per event, like before
    execute(<<~SQL.squish)
      INSERT INTO user_sessions (id, ip_addr, session_id, user_agent, created_at, updated_at)
      SELECT id, user_ip_addr, session_id, user_agent, created_at, updated_at FROM user_events
    SQL
    execute("UPDATE user_events SET user_session_id = id")
    execute("SELECT setval('user_sessions_id_seq', COALESCE((SELECT MAX(id) FROM user_sessions), 0) + 1, false)")
    change_column_null(:user_sessions, :session_id, false)
    change_column_null(:user_events, :user_session_id, false)
    add_foreign_key(:user_events, :user_sessions)
  end
end
