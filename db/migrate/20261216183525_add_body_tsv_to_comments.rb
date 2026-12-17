# frozen_string_literal: true

class AddBodyTsvToComments < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  GIN_INDEXES = %w[index_comments_on_body_tsv index_comments_on_lower_body_trgm].freeze

  def up
    Comment.without_timeout do
      # existing rows are filled in by a fixer
      add_column(:comments, :body_tsv, :tsvector, if_not_exists: true)

      # only fires when the body changes, so votes and score updates don't parse it again
      execute(<<~SQL)
        CREATE OR REPLACE FUNCTION comments_body_tsv_trigger() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN
            NEW.body_tsv := to_tsvector('english'::regconfig, COALESCE(NEW.body, ''));
            RETURN NEW;
        END;
        $$
      SQL
      execute(<<~SQL.squish)
        CREATE OR REPLACE TRIGGER comments_body_tsv_update BEFORE INSERT OR UPDATE OF body ON comments
        FOR EACH ROW EXECUTE FUNCTION comments_body_tsv_trigger()
      SQL

      add_index(:comments, :body_tsv, using: :gin, algorithm: :concurrently, if_not_exists: true)
      remove_index(:comments, name: "index_comments_on_to_tsvector_english_body", algorithm: :concurrently, if_exists: true)

      # with fastupdate on, whichever write fills the pending list flushes it, which can push votes and new comments past the statement timeout
      GIN_INDEXES.each do |index|
        alter_index(index, "SET (fastupdate = off)")
        execute("SELECT gin_clean_pending_list('#{index}'::regclass)")
      end
    end
  end

  def down
    Comment.without_timeout do
      GIN_INDEXES.each { |index| alter_index(index, "RESET (fastupdate)") }
      add_index(:comments, "to_tsvector('english', body)", using: :gin, name: "index_comments_on_to_tsvector_english_body", algorithm: :concurrently, if_not_exists: true)
      remove_index(:comments, :body_tsv, algorithm: :concurrently, if_exists: true)
      execute("DROP TRIGGER IF EXISTS comments_body_tsv_update ON comments")
      execute("DROP FUNCTION IF EXISTS comments_body_tsv_trigger()")
      remove_column(:comments, :body_tsv, if_exists: true)
    end
  end

  private

  # gives up instead of queueing every comments query behind slow readers for the lock
  def alter_index(index, clause)
    transaction do
      execute("SET LOCAL lock_timeout = '3s'")
      execute("ALTER INDEX #{index} #{clause}")
    end
  end
end
