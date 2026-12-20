# frozen_string_literal: true

# What they're called on the site is a setting now, so only the name in the code changes
class RenameDmailsToPrivateMessages < ActiveRecord::Migration[8.1]
  COLUMNS = {
    dmail_minute_limit:         :private_message_minute_limit,
    dmail_minute_limit_bypass:  :private_message_minute_limit_bypass,
    dmail_hour_limit:           :private_message_hour_limit,
    dmail_hour_limit_bypass:    :private_message_hour_limit_bypass,
    dmail_day_limit:            :private_message_day_limit,
    dmail_day_limit_bypass:     :private_message_day_limit_bypass,
    dmail_restricted_day_limit: :private_message_restricted_day_limit,
    dmail_max_size:             :private_message_max_size,
    enable_user_dmails:         :enable_user_private_messages,
  }.freeze
  TABLES = { dmails: :private_messages, dmail_filters: :private_message_filters }.freeze
  PREFERENCES = { disable_user_dmails: :disable_private_messages, allow_dmail_api: :allow_private_message_api }.freeze
  # rename_table doesn't rename these
  INDEXES = %w[lower_body_trgm to_tsvector_english_body].freeze

  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def up
    COLUMNS.each { |from, to| rename_column(:admin_config, from, to) }
    add_column(:admin_config, :private_message_name, :string, default: "DMail", null: false)
    add_column(:admin_config, :private_message_plural_name, :string, default: "DMails", null: false)
    rename_column(:users, :unread_dmail_count, :unread_private_message_count)
    TABLES.each { |from, to| rename_table(from, to) }
    INDEXES.each { |index| rename_index(:private_messages, "index_dmails_on_#{index}", "index_private_messages_on_#{index}") }
    rename_values("dmail", "private_message", "Dmail", "PrivateMessage")
    PREFERENCES.each { |from, to| rename_preference(from, to) }
    rename_constraints("dmail", "private_message")
    rename_foreign_keys(TABLES.values)
  end

  def down
    rename_constraints("private_message", "dmail")
    PREFERENCES.each { |from, to| rename_preference(to, from) }
    rename_values("private_message", "dmail", "PrivateMessage", "Dmail")
    INDEXES.each { |index| rename_index(:private_messages, "index_private_messages_on_#{index}", "index_dmails_on_#{index}") }
    TABLES.each { |from, to| rename_table(to, from) }
    rename_foreign_keys(TABLES.keys)
    rename_column(:users, :unread_private_message_count, :unread_dmail_count)
    remove_column(:admin_config, :private_message_plural_name)
    remove_column(:admin_config, :private_message_name)
    COLUMNS.each { |from, to| rename_column(:admin_config, to, from) }
  end

  private

  # postgres names not null constraints after their column, and they keep that name when it's renamed
  def rename_constraints(from, to)
    select_rows("SELECT conrelid::regclass::text, conname FROM pg_constraint WHERE contype = 'n' AND conname LIKE '%#{from}%' AND conrelid::regclass::text IN ('admin_config', 'users', 'private_messages', 'private_message_filters')").each do |table, name|
      execute("ALTER TABLE #{table} RENAME CONSTRAINT #{name} TO #{name.gsub(from, to)}")
    end
  end

  # foreign key names come from their table, and are also kept when it's renamed
  def rename_foreign_keys(tables)
    tables.each do |table|
      foreign_keys(table).each do |key|
        name = connection.send(:foreign_key_name, table, column: key.column)
        execute("ALTER TABLE #{table} RENAME CONSTRAINT #{key.name} TO #{name}") if key.name != name
      end
    end
  end

  def rename_preference(from, to)
    execute("UPDATE users SET preferences = (preferences - '#{from}') || jsonb_build_object('#{to}', true) WHERE preferences ? '#{from}'")
  end

  # everywhere else the names are stored
  def rename_values(from, to, from_model, to_model)
    execute("UPDATE tickets SET model_type = '#{to_model}' WHERE model_type = '#{from_model}'")
    execute("UPDATE idempotency_tokens SET resource_type = '#{to_model}' WHERE resource_type = '#{from_model}'")
    execute("UPDATE automod_rules SET targets = array_replace(targets, '#{from}s', '#{to}s')")
    execute(<<~SQL.squish)
      UPDATE notifications SET data = ((data::jsonb - ARRAY['#{from}_id', '#{from}_title'])
        || jsonb_build_object('#{to}_id', data::jsonb->'#{from}_id', '#{to}_title', data::jsonb->'#{from}_title'))::json
      WHERE category = 2 AND data::jsonb ? '#{from}_id'
    SQL
    execute(<<~SQL.squish)
      UPDATE api_keys SET permissions = ARRAY(SELECT regexp_replace(permission, '^(users/)?#{from}(s|_filters):', '\\1#{to}\\2:') FROM unnest(permissions) WITH ORDINALITY AS list(permission, position) ORDER BY position)
      WHERE array_to_string(permissions, ' ') ~ '#{from}(s|_filters):'
    SQL
    %i[oauth_applications oauth_access_grants oauth_access_tokens].each do |table|
      execute("UPDATE #{table} SET scopes = regexp_replace(scopes, '(^| )(users/)?#{from}(s|_filters):', '\\1\\2#{to}\\3:', 'g') WHERE scopes ~ '#{from}(s|_filters):'")
    end
  end
end
