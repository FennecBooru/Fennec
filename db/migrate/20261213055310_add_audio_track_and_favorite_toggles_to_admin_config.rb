# frozen_string_literal: true

class AddAudioTrackAndFavoriteTogglesToAdminConfig < ActiveRecord::Migration[8.1]
  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def change
    add_column(:admin_config, :enable_audio_tracks, :boolean, default: true, null: false)
    add_column(:admin_config, :enable_favorites, :boolean, default: true, null: false)
  end
end
