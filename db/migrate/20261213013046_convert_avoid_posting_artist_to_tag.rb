# frozen_string_literal: true

class ConvertAvoidPostingArtistToTag < ActiveRecord::Migration[8.1]
  def up
    add_reference(:avoid_postings, :tag, foreign_key: true, index: { unique: true })
    execute(<<~SQL.squish)
      UPDATE avoid_postings SET tag_id = tags.id
      FROM artists, tags
      WHERE artists.id = avoid_postings.artist_id AND tags.name = artists.name
    SQL
    change_column_null(:avoid_postings, :tag_id, false)
    remove_reference(:avoid_postings, :artist, foreign_key: true, index: { unique: true })
    rename_mod_action_value("artist_name", "tag_name")
  end

  def down
    add_reference(:avoid_postings, :artist, foreign_key: true, index: { unique: true })
    # non-artist tags get an artist, their tag's category is left alone
    execute(<<~SQL.squish)
      INSERT INTO artists (name, creator_id, creator_ip_addr, updater_id, updater_ip_addr, created_at, updated_at)
      SELECT tags.name, avoid_postings.creator_id, avoid_postings.creator_ip_addr, avoid_postings.creator_id, avoid_postings.creator_ip_addr, NOW(), NOW()
      FROM avoid_postings
      JOIN tags ON tags.id = avoid_postings.tag_id
      WHERE NOT EXISTS (SELECT 1 FROM artists WHERE artists.name = tags.name)
    SQL
    execute(<<~SQL.squish)
      UPDATE avoid_postings SET artist_id = artists.id
      FROM tags, artists
      WHERE tags.id = avoid_postings.tag_id AND artists.name = tags.name
    SQL
    change_column_null(:avoid_postings, :artist_id, false)
    remove_reference(:avoid_postings, :tag, foreign_key: true, index: { unique: true })
    rename_mod_action_value("tag_name", "artist_name")
  end

  private

  def rename_mod_action_value(from, to)
    execute(<<~SQL.squish)
      UPDATE mod_actions SET "values" = (("values"::jsonb - '#{from}') || jsonb_build_object('#{to}', "values"::jsonb -> '#{from}'))::json
      WHERE action LIKE 'avoid\\_posting\\_%' AND ("values"::jsonb) ? '#{from}'
    SQL
  end
end
