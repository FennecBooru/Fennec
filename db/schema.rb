# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_19_221845) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

  create_table "admin_config", id: :text, default: "config", force: :cascade do |t|
    t.integer "comment_bump_threshold", default: 40, null: false
    t.integer "pending_uploads_limit", default: 3, null: false
    t.integer "comment_limit", default: 15, null: false
    t.integer "comment_limit_bypass", default: 15, null: false
    t.integer "comment_vote_limit", default: 25, null: false
    t.integer "comment_vote_limit_bypass", default: 15, null: false
    t.integer "post_vote_limit", default: 1000, null: false
    t.integer "post_vote_limit_bypass", default: 15, null: false
    t.integer "dmail_minute_limit", default: 2, null: false
    t.integer "dmail_minute_limit_bypass", default: 20, null: false
    t.integer "dmail_hour_limit", default: 30, null: false
    t.integer "dmail_hour_limit_bypass", default: 20, null: false
    t.integer "dmail_day_limit", default: 60, null: false
    t.integer "dmail_day_limit_bypass", default: 20, null: false
    t.integer "dmail_restricted_day_limit", default: 5, null: false
    t.integer "tag_suggestion_limit", default: 15, null: false
    t.integer "tag_suggestion_limit_bypass", default: 15, null: false
    t.integer "forum_vote_limit", default: 25, null: false
    t.integer "forum_vote_limit_bypass", default: 15, null: false
    t.integer "artist_edit_limit", default: 25, null: false
    t.integer "artist_edit_limit_bypass", default: 15, null: false
    t.integer "wiki_edit_limit", default: 60, null: false
    t.integer "wiki_edit_limit_bypass", default: 15, null: false
    t.integer "note_edit_limit", default: 50, null: false
    t.integer "note_edit_limit_bypass", default: 15, null: false
    t.integer "pool_limit", default: 2, null: false
    t.integer "pool_limit_bypass", default: 15, null: false
    t.integer "pool_edit_limit", default: 10, null: false
    t.integer "pool_edit_limit_bypass", default: 15, null: false
    t.integer "pool_post_edit_limit", default: 30, null: false
    t.integer "pool_post_edit_limit_bypass", default: 15, null: false
    t.integer "post_edit_limit", default: 150, null: false
    t.integer "post_edit_limit_bypass", default: 15, null: false
    t.integer "post_appeal_limit", default: 5, null: false
    t.integer "post_appeal_limit_bypass", default: 15, null: false
    t.integer "post_flag_limit", default: 20, null: false
    t.integer "post_flag_limit_bypass", default: 15, null: false
    t.integer "hourly_upload_limit", default: 30, null: false
    t.integer "ticket_limit", default: 30, null: false
    t.integer "ticket_limit_bypass", default: 15, null: false
    t.integer "pool_category_change_limit", default: 30, null: false
    t.integer "post_replacement_per_day_limit", default: 2, null: false
    t.integer "post_replacement_per_day_limit_bypass", default: 20, null: false
    t.integer "post_replacement_per_post_limit", default: 5, null: false
    t.integer "post_replacement_per_post_limit_bypass", default: 20, null: false
    t.integer "compact_uploader_minimum_posts", default: 10, null: false
    t.jsonb "bur_entry_limit", default: {"10" => 50, "40" => -1}, null: false
    t.integer "max_numbered_pages", default: 1000, null: false
    t.integer "max_per_page", default: 500, null: false
    t.integer "comment_max_size", default: 10000, null: false
    t.integer "dmail_max_size", default: 50000, null: false
    t.integer "forum_post_max_size", default: 50000, null: false
    t.integer "forum_category_description_max_size", default: 250, null: false
    t.integer "note_max_size", default: 1000, null: false
    t.integer "pool_description_max_size", default: 10000, null: false
    t.integer "post_description_max_size", default: 50000, null: false
    t.integer "ticket_max_size", default: 5000, null: false
    t.integer "user_about_max_size", default: 50000, null: false
    t.integer "blacklisted_tags_max_size", default: 150000, null: false
    t.integer "custom_style_max_size", default: 500000, null: false
    t.integer "wiki_page_max_size", default: 250000, null: false
    t.integer "user_feedback_max_size", default: 20000, null: false
    t.integer "news_update_max_size", default: 50000, null: false
    t.integer "pool_post_limit", default: 1000, null: false
    t.integer "pool_post_limit_bypass", default: 40, null: false
    t.integer "set_post_limit", default: 10000, null: false
    t.integer "set_post_limit_bypass", default: 40, null: false
    t.integer "disapproval_message_max_size", default: 250, null: false
    t.integer "max_upload_per_request", default: 75, null: false
    t.integer "max_file_size", default: 200, null: false
    t.jsonb "max_file_sizes", default: {"gif" => 30, "jpg" => 100, "mp4" => 200, "png" => 100, "apng" => 30, "webm" => 200, "webp" => 100}, null: false
    t.jsonb "max_mascot_file_sizes", default: {"jpg" => 1000, "png" => 1000, "webp" => 1000}, null: false
    t.integer "max_video_duration", default: 1800, null: false
    t.integer "max_image_resolution", default: 441, null: false
    t.integer "max_tags_per_post", default: 2000, null: false
    t.boolean "enable_signups", default: true, null: false
    t.boolean "user_approvals_enabled", default: true, null: false
    t.boolean "enable_email_verification", default: false, null: false
    t.boolean "enable_stale_forum_topics", default: true, null: false
    t.boolean "enable_sock_puppet_validation", default: false, null: false
    t.integer "forum_topic_stale_window", default: 180, null: false
    t.integer "forum_topic_aibur_stale_window", default: 365, null: false
    t.string "flag_notice_wiki_page", default: "internal:flag_notice", null: false
    t.string "replacement_notice_wiki_page", default: "internal:replacement_notice", null: false
    t.string "avoid_posting_notice_wiki_page", default: "internal:avoid_posting_notice", null: false
    t.string "discord_notice_wiki_page", default: "internal:discord_notice", null: false
    t.string "rules_body_wiki_page", default: "internal:rules_body", null: false
    t.string "restricted_notice_wiki_page", default: "internal:restricted_notice", null: false
    t.string "rejected_notice_wiki_page", default: "internal:rejected_notice", null: false
    t.string "appeal_notice_wiki_page", default: "internal:appeal_notice", null: false
    t.string "ban_notice_wiki_page", default: "internal:ban_notice", null: false
    t.string "user_approved_wiki_page", default: "internal:user_approved", null: false
    t.string "user_rejected_wiki_page", default: "internal:user_rejected", null: false
    t.integer "records_per_page", default: 100, null: false
    t.jsonb "tag_change_request_update_limit", default: {"15" => 500, "20" => 1000, "30" => 10000, "40" => 100000, "50" => -1}, null: false
    t.jsonb "followed_tag_limit", default: {"10" => 100, "15" => 500, "20" => 1000}, null: false
    t.jsonb "tag_type_edit_limit", default: {"10" => 100, "15" => 1000, "20" => 10000, "40" => -1}, null: false
    t.jsonb "tag_type_edit_implicit_limit", default: {"10" => 100, "15" => 1000}, null: false
    t.integer "alias_category_change_cutoff", default: 10000, null: false
    t.integer "max_multi_count", default: 100, null: false
    t.string "takedown_email", default: "admin@localhost", null: false
    t.string "contact_email", default: "admin@localhost", null: false
    t.string "default_user_timezone", default: "Central Time (US & Canada)"
    t.integer "alias_and_implication_forum_category", default: 1, null: false
    t.integer "default_forum_category", default: 1, null: false
    t.integer "upload_whitelists_forum_topic", default: 0, null: false
    t.integer "post_sample_size", default: 300, null: false
    t.datetime "updated_at"
    t.boolean "flag_ai_posts", default: true, null: false
    t.boolean "tag_ai_posts", default: true, null: false
    t.integer "ai_confidence_threshold", default: 50, null: false
    t.integer "post_flag_note_max_size", default: 10000, null: false
    t.integer "pool_category_change_cutoff", default: 30, null: false
    t.integer "pool_category_change_cutoff_bypass", default: 20, null: false
    t.integer "pool_name_max_size", default: 250, null: false
    t.string "default_blacklist", default: "", null: false
    t.string "safeblocked_tags", default: "", null: false
    t.boolean "enable_autotagging", default: true, null: false
    t.boolean "enable_image_cropping", default: true, null: false
    t.boolean "enable_bad_sources", default: true, null: false
    t.boolean "safe_mode", default: false, null: false
    t.integer "show_tag_scripting", default: 15, null: false
    t.integer "show_backtrace", default: 20, null: false
    t.integer "bur_nuke", default: 40, null: false
    t.string "app_name", default: "Fennec", null: false
    t.string "canonical_app_name", default: "Fennec", null: false
    t.string "app_description", default: "Furry image booru.", null: false
    t.string "anonymous_user_name", default: "Anonymous", null: false
    t.string "system_user_name", default: "System", null: false
    t.jsonb "image_width", default: {"max" => 40000, "min" => 300}, null: false
    t.jsonb "image_height", default: {"max" => 40000, "min" => 300}, null: false
    t.jsonb "mascot_width", default: {"max" => 1000, "min" => 250}, null: false
    t.jsonb "mascot_height", default: {"max" => 1000, "min" => 250}, null: false
    t.jsonb "postgres_query_timeout", default: {"0" => 3000, "15" => 6000, "19" => 9000}, null: false
    t.jsonb "elasticsearch_query_timeout", default: {"0" => 3000, "15" => 6000, "19" => 9000}, null: false
    t.jsonb "elasticsearch_request_timeout", default: {"0" => 5, "15" => 10, "19" => 15}, null: false
    t.jsonb "request_cycle_timeout", default: {"0" => 10000, "15" => 20000, "19" => 30000}, null: false
    t.boolean "enable_db_exports", default: false, null: false
    t.string "blacklisted_preview_url", default: "/images/blacklisted-preview.png", null: false
    t.string "deleted_preview_url", default: "/images/deleted-preview.png", null: false
    t.string "download_preview_url", default: "/images/download-preview.png", null: false
    t.string "missing_preview_url", default: "/images/missing-preview.png", null: false
    t.string "placeholder_preview_url", default: "/images/placeholder-preview.png", null: false
    t.jsonb "tag_query_limit", default: {"0" => 40}, null: false
    t.integer "anonymous_hard_tag_limit", default: 40, null: false
    t.integer "post_set_create_limit", default: 6, null: false
    t.integer "post_set_create_limit_bypass", default: 20, null: false
    t.jsonb "post_set_limit", default: {"4" => 5, "10" => 75, "15" => 150, "40" => -1}, null: false
    t.integer "character_edit_limit", default: 25, null: false
    t.integer "character_edit_limit_bypass", default: 15, null: false
    t.boolean "enable_takedowns", default: false, null: false
    t.integer "audio_track_per_day_limit", default: 2, null: false
    t.integer "audio_track_per_day_limit_bypass", default: 20, null: false
    t.integer "audio_track_per_post_limit", default: 5, null: false
    t.integer "audio_track_per_post_limit_bypass", default: 20, null: false
    t.string "privacy_policy_wiki_page", default: "help:privacy_policy", null: false
    t.string "terms_of_service_wiki_page", default: "help:terms_of_service", null: false
    t.string "contact_wiki_page", default: "help:contact", null: false
    t.string "takedown_wiki_page", default: "help:takedown", null: false
    t.string "takedown_verification_wiki_page", default: "help:takedown_verification", null: false
    t.string "staff_wiki_page", default: "help:staff", null: false
    t.string "home_wiki_page", default: "help:home", null: false
    t.jsonb "site_icon_size", default: {"max" => 10000, "min" => 512}, null: false
    t.jsonb "max_site_asset_file_sizes", default: {"jpg" => 10240, "png" => 10240, "webp" => 10240}, null: false
    t.jsonb "domain_icon_size", default: {"max" => 256, "min" => 16}, null: false
    t.jsonb "max_domain_icon_file_sizes", default: {"gif" => 256, "jpg" => 256, "png" => 256, "webp" => 256}, null: false
    t.boolean "enable_recommendations", default: true, null: false
    t.boolean "enable_avoid_posting", default: true, null: false
    t.boolean "enable_tag_following", default: true, null: false
    t.boolean "enable_reports", default: true, null: false
    t.boolean "enable_view_tracking", default: true, null: false
    t.boolean "enable_search_tracking", default: true, null: false
    t.boolean "enable_api_key_usage_tracking", default: true, null: false
    t.boolean "enable_post_approvals", default: true, null: false
    t.boolean "enable_post_appeals", default: true, null: false
    t.boolean "enable_replacement_approvals", default: true, null: false
    t.boolean "enable_rules", default: true, null: false
    t.boolean "enable_user_feedback", default: true, null: false
    t.boolean "enable_discord", default: true, null: false
    t.boolean "enable_forums", default: true, null: false
    t.boolean "enable_pools", default: true, null: false
    t.boolean "enable_post_sets", default: true, null: false
    t.boolean "enable_wiki", default: true, null: false
    t.boolean "enable_comments", default: true, null: false
    t.boolean "enable_artist_pages", default: true, null: false
    t.boolean "enable_character_pages", default: true, null: false
    t.boolean "enable_character_groups", default: true, null: false
    t.boolean "enable_notes", default: true, null: false
    t.boolean "enable_api_keys", default: true, null: false
    t.boolean "enable_upload_whitelist", default: true, null: false
    t.boolean "enable_mascots", default: true, null: false
    t.boolean "enable_tickets", default: true, null: false
    t.boolean "enable_post_flags", default: true, null: false
    t.integer "uploader_minimum_tags", default: 4, null: false
    t.boolean "enable_pool_artists", default: true, null: false
    t.boolean "enable_uploader_verification", default: true, null: false
    t.integer "exception_log_retention", default: 0, null: false
    t.boolean "enable_ratings", default: true, null: false
    t.string "anonymous_restricted_search_terms", default: "", null: false
    t.integer "anonymous_negated_tag_limit", default: -1, null: false
    t.boolean "enable_oauth", default: false, null: false
    t.integer "oauth_application_limit", default: 5, null: false
    t.string "avoid_posting_categories", default: "artist character", null: false
    t.boolean "enable_automod", default: true, null: false
    t.boolean "enable_post_replacements", default: true, null: false
    t.boolean "enable_audio_tracks", default: true, null: false
    t.boolean "enable_favorites", default: true, null: false
    t.boolean "enable_user_dmails", default: true, null: false
    t.boolean "enable_tag_change_requests", default: true, null: false
    t.jsonb "plugin_settings", default: {}, null: false
    t.jsonb "related_tag_limit", default: {"0" => 300}, null: false
    t.integer "wiki_page_max_featured_posts", default: 6, null: false
    t.jsonb "max_staff_file_sizes", default: {"7z" => 100, "csv" => 100, "gif" => 100, "jpg" => 100, "log" => 100, "mp4" => 100, "png" => 100, "txt" => 100, "zip" => 100, "json" => 100, "webm" => 100, "webp" => 100}, null: false
  end

  create_table "api_keys", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "key", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "name", default: "", null: false
    t.string "permissions", default: [], null: false, array: true
    t.inet "permitted_ip_addresses", default: [], null: false, array: true
    t.integer "uses", default: 0, null: false
    t.datetime "last_used_at"
    t.inet "last_ip_address"
    t.index ["key"], name: "index_api_keys_on_key", unique: true
    t.index ["name", "user_id"], name: "index_api_keys_on_name_and_user_id", unique: true
  end

  create_table "archive_import_items", force: :cascade do |t|
    t.bigint "archive_import_id", null: false
    t.string "path", null: false
    t.string "status", default: "pending", null: false
    t.text "status_message"
    t.string "md5"
    t.bigint "post_id"
    t.bigint "e621_id"
    t.bigint "parent_e621_id"
    t.bigint "e621_pool_ids", default: [], null: false, array: true
    t.jsonb "data"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["archive_import_id", "path"], name: "index_archive_import_items_on_archive_import_id_and_path", unique: true
    t.index ["archive_import_id"], name: "index_archive_import_items_on_archive_import_id"
    t.index ["e621_id"], name: "index_archive_import_items_on_e621_id"
    t.index ["parent_e621_id"], name: "index_archive_import_items_on_parent_e621_id"
    t.index ["post_id"], name: "index_archive_import_items_on_post_id"
  end

  create_table "archive_import_pools", force: :cascade do |t|
    t.bigint "e621_id", null: false
    t.bigint "pool_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["e621_id"], name: "index_archive_import_pools_on_e621_id", unique: true
  end

  create_table "archive_import_subscriptions", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "query", null: false
    t.boolean "import_pools", default: false, null: false
    t.integer "interval_hours", default: 24, null: false
    t.bigint "last_e621_id"
    t.datetime "last_checked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_archive_import_subscriptions_on_creator_id"
  end

  create_table "archive_imports", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "kind", default: "folder", null: false
    t.string "path", default: "", null: false
    t.string "query", default: "", null: false
    t.boolean "move_done", default: false, null: false
    t.boolean "import_pools", default: false, null: false
    t.string "status", default: "pending", null: false
    t.text "status_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "subscription_id"
    t.boolean "merge_tags", default: false, null: false
    t.jsonb "options", default: {}, null: false
    t.index ["creator_id"], name: "index_archive_imports_on_creator_id"
    t.index ["subscription_id"], name: "index_archive_imports_on_subscription_id"
  end

  create_table "artist_urls", force: :cascade do |t|
    t.bigint "artist_id", null: false
    t.text "url", null: false
    t.text "normalized_url", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "is_active", default: true, null: false
    t.index ["artist_id", "url"], name: "index_artist_urls_on_artist_id_and_url", unique: true
    t.index ["artist_id"], name: "index_artist_urls_on_artist_id"
    t.index ["normalized_url"], name: "index_artist_urls_on_normalized_url_pattern", opclass: :text_pattern_ops
    t.index ["normalized_url"], name: "index_artist_urls_on_normalized_url_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["url"], name: "index_artist_urls_on_url_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "artist_versions", force: :cascade do |t|
    t.bigint "artist_id", null: false
    t.string "name", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "other_names", default: [], null: false, array: true
    t.text "urls", default: [], null: false, array: true
    t.boolean "notes_changed", default: false
    t.bigint "linked_user_id"
    t.index ["artist_id"], name: "index_artist_versions_on_artist_id"
    t.index ["created_at"], name: "index_artist_versions_on_created_at"
    t.index ["linked_user_id"], name: "index_artist_versions_on_linked_user_id"
    t.index ["name"], name: "index_artist_versions_on_name"
    t.index ["updater_id"], name: "index_artist_versions_on_updater_id"
    t.index ["updater_ip_addr"], name: "index_artist_versions_on_updater_ip_addr"
  end

  create_table "artists", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "creator_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "other_names", default: [], null: false, array: true
    t.bigint "linked_user_id"
    t.boolean "is_locked", default: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["linked_user_id"], name: "index_artists_on_linked_user_id"
    t.index ["name"], name: "index_artists_on_name", unique: true
    t.index ["name"], name: "index_artists_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["other_names"], name: "index_artists_on_other_names", using: :gin
    t.index ["updater_id"], name: "index_artists_on_updater_id"
  end

  create_table "audio_track_media_assets", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "media_metadata_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "checksum", limit: 32
    t.string "md5", limit: 32
    t.string "file_ext", limit: 4
    t.boolean "is_animated_png"
    t.boolean "is_animated_gif"
    t.boolean "is_animated_webp"
    t.integer "file_size"
    t.integer "image_width"
    t.integer "image_height"
    t.decimal "duration"
    t.integer "framecount"
    t.string "pixel_hash", limit: 32
    t.string "status", default: "pending", null: false
    t.string "status_message"
    t.integer "last_chunk_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["checksum"], name: "index_audio_track_media_assets_on_checksum"
    t.index ["creator_id"], name: "index_audio_track_media_assets_on_creator_id"
    t.index ["md5"], name: "index_audio_track_media_assets_on_md5"
    t.index ["media_metadata_id"], name: "index_audio_track_media_assets_on_media_metadata_id"
    t.index ["pixel_hash"], name: "index_audio_track_media_assets_on_pixel_hash"
  end

  create_table "audio_tracks", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "audio_track_media_asset_id", null: false
    t.bigint "creator_id", null: false
    t.bigint "approver_id"
    t.bigint "rejector_id"
    t.inet "creator_ip_addr", null: false
    t.string "label", null: false
    t.string "reason"
    t.string "rejection_reason"
    t.boolean "is_default", default: false, null: false
    t.integer "sequence_number", null: false
    t.string "file_md5", limit: 32, null: false
    t.string "status", default: "uploading", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["approver_id"], name: "index_audio_tracks_on_approver_id"
    t.index ["audio_track_media_asset_id"], name: "index_audio_tracks_on_audio_track_media_asset_id"
    t.index ["creator_id"], name: "index_audio_tracks_on_creator_id"
    t.index ["post_id", "file_md5"], name: "index_audio_tracks_on_post_id_and_file_md5"
    t.index ["post_id", "file_md5"], name: "index_audio_tracks_on_post_id_file_md5_default_approved", unique: true, where: "((is_default = true) AND ((status)::text = 'approved'::text))"
    t.index ["post_id", "sequence_number"], name: "index_audio_tracks_on_post_id_and_sequence_number", unique: true
    t.index ["post_id"], name: "index_audio_tracks_on_post_id"
    t.index ["rejector_id"], name: "index_audio_tracks_on_rejector_id"
  end

  create_table "automod_rules", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "name", null: false
    t.text "description", default: "", null: false
    t.text "regex", null: false
    t.boolean "enabled", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "targets", default: [], null: false, array: true
    t.index "lower((name)::text)", name: "index_automod_rules_on_lower_name", unique: true
    t.index ["creator_id"], name: "index_automod_rules_on_creator_id"
    t.index ["updater_id"], name: "index_automod_rules_on_updater_id"
  end

  create_table "avoid_posting_versions", force: :cascade do |t|
    t.bigint "updater_id", null: false
    t.bigint "avoid_posting_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "details", default: "", null: false
    t.string "staff_notes", default: "", null: false
    t.boolean "is_active", default: true, null: false
    t.datetime "updated_at", null: false
    t.index ["avoid_posting_id"], name: "index_avoid_posting_versions_on_avoid_posting_id"
    t.index ["updater_id"], name: "index_avoid_posting_versions_on_updater_id"
  end

  create_table "avoid_postings", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "updater_id", null: false
    t.inet "creator_ip_addr", null: false
    t.inet "updater_ip_addr", null: false
    t.string "details", default: "", null: false
    t.string "staff_notes", default: "", null: false
    t.boolean "is_active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "tag_id", null: false
    t.index ["creator_id"], name: "index_avoid_postings_on_creator_id"
    t.index ["tag_id"], name: "index_avoid_postings_on_tag_id", unique: true
    t.index ["updater_id"], name: "index_avoid_postings_on_updater_id"
  end

  create_table "bans", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.text "reason", null: false
    t.bigint "creator_id", null: false
    t.datetime "expires_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.boolean "is_deleted", default: false, null: false
    t.index ["creator_id"], name: "index_bans_on_creator_id"
    t.index ["expires_at"], name: "index_bans_on_expires_at"
    t.index ["updater_id"], name: "index_bans_on_updater_id"
    t.index ["user_id"], name: "index_bans_on_user_id"
  end

  create_table "bulk_update_request_imports", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.bigint "forum_topic_id"
    t.text "script", null: false
    t.string "status", default: "pending", null: false
    t.text "status_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_bulk_update_request_imports_on_creator_id"
    t.index ["forum_topic_id"], name: "index_bulk_update_request_imports_on_forum_topic_id"
    t.index ["status"], name: "index_bulk_update_request_imports_on_status"
    t.index ["updater_id"], name: "index_bulk_update_request_imports_on_updater_id"
  end

  create_table "bulk_update_request_versions", force: :cascade do |t|
    t.bigint "bulk_update_request_id", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "script", null: false
    t.boolean "script_changed", default: false, null: false
    t.string "status", null: false
    t.boolean "status_changed", default: false, null: false
    t.string "title", null: false
    t.boolean "title_changed", default: false, null: false
    t.integer "version", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["bulk_update_request_id"], name: "index_bulk_update_request_versions_on_bulk_update_request_id"
    t.index ["updater_id"], name: "index_bulk_update_request_versions_on_updater_id"
  end

  create_table "bulk_update_requests", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "forum_topic_id"
    t.text "script", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "approver_id"
    t.bigint "forum_post_id"
    t.text "title", default: "", null: false
    t.inet "creator_ip_addr", default: "127.0.0.1", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.jsonb "undo_data", default: [], null: false
    t.text "reason"
    t.index ["forum_post_id"], name: "index_bulk_update_requests_on_forum_post_id"
    t.index ["updater_id"], name: "index_bulk_update_requests_on_updater_id"
  end

  create_table "character_urls", force: :cascade do |t|
    t.bigint "character_id", null: false
    t.text "url", null: false
    t.text "normalized_url", null: false
    t.boolean "is_active", default: true, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["character_id", "url"], name: "index_character_urls_on_character_id_and_url", unique: true
    t.index ["character_id"], name: "index_character_urls_on_character_id"
    t.index ["normalized_url"], name: "index_character_urls_on_normalized_url_pattern", opclass: :text_pattern_ops
    t.index ["normalized_url"], name: "index_character_urls_on_normalized_url_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["url"], name: "index_character_urls_on_url_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "character_versions", force: :cascade do |t|
    t.bigint "character_id", null: false
    t.string "name", null: false
    t.text "urls", default: [], null: false, array: true
    t.boolean "notes_changed", default: false, null: false
    t.boolean "cover_post_changed", default: false, null: false
    t.boolean "cover_caption_changed", default: false, null: false
    t.jsonb "custom_attributes", default: [], null: false
    t.boolean "custom_attributes_changed", default: false, null: false
    t.bigint "owner_user_id"
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["character_id"], name: "index_character_versions_on_character_id"
    t.index ["created_at"], name: "index_character_versions_on_created_at"
    t.index ["name"], name: "index_character_versions_on_name"
    t.index ["owner_user_id"], name: "index_character_versions_on_owner_user_id"
    t.index ["updater_id"], name: "index_character_versions_on_updater_id"
    t.index ["updater_ip_addr"], name: "index_character_versions_on_updater_ip_addr"
  end

  create_table "characters", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "is_locked", default: false, null: false
    t.bigint "owner_user_id"
    t.bigint "cover_post_id"
    t.string "cover_caption"
    t.jsonb "custom_attributes", default: [], null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["cover_post_id"], name: "index_characters_on_cover_post_id"
    t.index ["name"], name: "index_characters_on_name", unique: true
    t.index ["name"], name: "index_characters_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["owner_user_id"], name: "index_characters_on_owner_user_id"
    t.index ["updater_id"], name: "index_characters_on_updater_id"
  end

  create_table "comment_votes", force: :cascade do |t|
    t.bigint "comment_id", null: false
    t.bigint "user_id", null: false
    t.integer "score", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "user_ip_addr", null: false
    t.boolean "is_locked", default: false, null: false
    t.index ["comment_id", "user_id"], name: "index_comment_votes_on_comment_id_and_user_id", unique: true
    t.index ["comment_id"], name: "index_comment_votes_on_comment_id"
    t.index ["created_at"], name: "index_comment_votes_on_created_at"
    t.index ["user_id"], name: "index_comment_votes_on_user_id"
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "creator_id", null: false
    t.text "body", null: false
    t.inet "creator_ip_addr", null: false
    t.integer "score", default: 0, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.boolean "do_not_bump_post", default: false, null: false
    t.boolean "is_hidden", default: false, null: false
    t.boolean "is_sticky", default: false, null: false
    t.integer "warning_type"
    t.bigint "warning_user_id"
    t.bigint "notified_mentions", default: [], null: false, array: true
    t.boolean "is_spam", default: false, null: false
    t.tsvector "body_tsv"
    t.index "lower(body) gin_trgm_ops) WITH (fastupdate=off", name: "index_comments_on_lower_body_trgm", using: :gin
    t.index ["body_tsv"], name: "index_comments_on_body_tsv", using: :gin
    t.index ["creator_id", "post_id"], name: "index_comments_on_creator_id_and_post_id"
    t.index ["creator_id"], name: "index_comments_on_creator_id"
    t.index ["creator_ip_addr"], name: "index_comments_on_creator_ip_addr"
    t.index ["post_id", "is_hidden"], name: "index_comments_on_post_id_and_is_hidden"
    t.index ["post_id"], name: "index_comments_on_post_id"
  end

  create_table "db_exports", force: :cascade do |t|
    t.string "name", null: false
    t.date "date", null: false
    t.bigint "file_size", default: 0, null: false
    t.string "checksum"
    t.jsonb "columns", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["date"], name: "index_db_exports_on_date"
    t.index ["name", "date"], name: "index_db_exports_on_name_and_date", unique: true
  end

  create_table "destroyed_posts", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.string "md5", null: false
    t.bigint "destroyer_id", null: false
    t.inet "destroyer_ip_addr", null: false
    t.bigint "uploader_id", null: false
    t.inet "uploader_ip_addr", null: false
    t.datetime "upload_date", precision: nil
    t.json "post_data", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "reason", default: "", null: false
    t.boolean "notify", default: true, null: false
  end

  create_table "dmail_filters", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.text "words", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.index ["user_id"], name: "index_dmail_filters_on_user_id", unique: true
  end

  create_table "dmails", force: :cascade do |t|
    t.bigint "from_id", null: false
    t.bigint "to_id", null: false
    t.text "title", null: false
    t.text "body", null: false
    t.boolean "is_read", default: false, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "from_ip_addr", null: false
    t.string "key", default: "", null: false
    t.bigint "respond_to_id"
    t.boolean "is_spam", default: false, null: false
    t.boolean "is_deleted_by_sender", default: false, null: false
    t.boolean "is_deleted_by_recipient", default: false, null: false
    t.bigint "parent_id"
    t.jsonb "reference_data", default: {}, null: false
    t.index "lower(body) gin_trgm_ops", name: "index_dmails_on_lower_body_trgm", using: :gin
    t.index "to_tsvector('english'::regconfig, body)", name: "index_dmails_on_to_tsvector_english_body", using: :gin
    t.index ["from_ip_addr"], name: "index_dmails_on_from_ip_addr"
    t.index ["is_read"], name: "index_dmails_on_is_read"
    t.index ["parent_id"], name: "index_dmails_on_parent_id"
    t.index ["respond_to_id"], name: "index_dmails_on_respond_to_id"
  end

  create_table "domain_icon_media_assets", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "media_metadata_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "checksum", limit: 32
    t.string "md5", limit: 32
    t.string "file_ext", limit: 4
    t.boolean "is_animated_png"
    t.boolean "is_animated_gif"
    t.boolean "is_animated_webp"
    t.integer "file_size"
    t.integer "image_width"
    t.integer "image_height"
    t.decimal "duration"
    t.integer "framecount"
    t.string "pixel_hash", limit: 32
    t.string "status", default: "pending", null: false
    t.string "status_message"
    t.integer "last_chunk_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["checksum"], name: "index_domain_icon_media_assets_on_checksum"
    t.index ["creator_id"], name: "index_domain_icon_media_assets_on_creator_id"
    t.index ["md5"], name: "index_domain_icon_media_assets_on_md5"
    t.index ["media_metadata_id"], name: "index_domain_icon_media_assets_on_media_metadata_id"
    t.index ["pixel_hash"], name: "index_domain_icon_media_assets_on_pixel_hash"
  end

  create_table "domain_icons", force: :cascade do |t|
    t.string "domain", null: false
    t.string "aliases", default: [], null: false, array: true
    t.bigint "domain_icon_media_asset_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_domain_icons_on_creator_id"
    t.index ["domain"], name: "index_domain_icons_on_domain", unique: true
    t.index ["domain_icon_media_asset_id"], name: "index_domain_icons_on_domain_icon_media_asset_id"
    t.index ["updater_id"], name: "index_domain_icons_on_updater_id"
  end

  create_table "dtext_links", force: :cascade do |t|
    t.string "model_type", null: false
    t.bigint "model_id", null: false
    t.integer "link_type", null: false
    t.string "link_target", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["link_target", "model_type", "model_id"], name: "index_dtext_links_on_link_target_and_model_type_and_model_id", unique: true
    t.index ["link_target"], name: "index_dtext_links_on_link_target", opclass: :text_pattern_ops
    t.index ["link_type"], name: "index_dtext_links_on_link_type"
    t.index ["model_type", "model_id"], name: "index_dtext_links_on_model"
  end

  create_table "edit_histories", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "body", null: false
    t.text "subject"
    t.string "versionable_type", limit: 100, null: false
    t.bigint "versionable_id", null: false
    t.integer "version", null: false
    t.inet "updater_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.text "edit_type", default: "original", null: false
    t.jsonb "extra_data", default: {}, null: false
    t.index ["updater_id"], name: "index_edit_histories_on_updater_id"
    t.index ["versionable_id", "versionable_type"], name: "index_edit_histories_on_versionable_id_and_versionable_type"
  end

  create_table "email_blacklists", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "domain", null: false
    t.bigint "creator_id", null: false
    t.string "reason", null: false
    t.inet "creator_ip_addr", null: false
    t.index "lower((domain)::text)", name: "index_email_blacklists_on_lower_domain", unique: true
  end

  create_table "exception_logs", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "class_name", null: false
    t.inet "ip_addr", null: false
    t.string "version", null: false
    t.text "extra_params", default: "{}", null: false
    t.text "message", null: false
    t.text "trace", null: false
    t.uuid "code", null: false
    t.bigint "user_id"
  end

  create_table "favorites", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "post_id", null: false
    t.datetime "created_at", precision: nil, default: -> { "now()" }, null: false
    t.index ["post_id"], name: "index_favorites_on_post_id"
    t.index ["user_id", "post_id"], name: "index_favorites_on_user_id_and_post_id", unique: true
    t.index ["user_id"], name: "index_favorites_on_user_id"
  end

  create_table "fixes", id: false, force: :cascade do |t|
    t.integer "id", null: false
    t.integer "index"
    t.index ["id", "index"], name: "index_fixes_on_id_and_index", unique: true, nulls_not_distinct: true
  end

  create_table "forum_categories", force: :cascade do |t|
    t.string "name", null: false
    t.integer "order", null: false
    t.integer "can_view", default: 0, null: false
    t.integer "can_create", default: 10, null: false
    t.text "description", default: "", null: false
    t.integer "topic_count", default: 0, null: false
    t.integer "post_count", default: 0, null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower((name)::text)", name: "index_forum_categories_on_lower_name", unique: true
    t.index ["creator_id"], name: "index_forum_categories_on_creator_id"
    t.index ["updater_id"], name: "index_forum_categories_on_updater_id"
  end

  create_table "forum_category_visits", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "forum_category_id", null: false
    t.datetime "last_read_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index ["forum_category_id"], name: "index_forum_category_visits_on_forum_category_id"
    t.index ["last_read_at"], name: "index_forum_category_visits_on_last_read_at"
    t.index ["user_id"], name: "index_forum_category_visits_on_user_id"
  end

  create_table "forum_post_votes", force: :cascade do |t|
    t.bigint "forum_post_id", null: false
    t.bigint "user_id", null: false
    t.integer "score", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "user_ip_addr", null: false
    t.index ["forum_post_id", "user_id"], name: "index_forum_post_votes_on_forum_post_id_and_user_id", unique: true
    t.index ["forum_post_id"], name: "index_forum_post_votes_on_forum_post_id"
  end

  create_table "forum_posts", force: :cascade do |t|
    t.bigint "topic_id", null: false
    t.bigint "creator_id", null: false
    t.bigint "updater_id", null: false
    t.text "body", null: false
    t.boolean "is_hidden", default: false, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "creator_ip_addr", null: false
    t.integer "warning_type"
    t.bigint "warning_user_id"
    t.bigint "tag_change_request_id"
    t.string "tag_change_request_type"
    t.bigint "notified_mentions", default: [], null: false, array: true
    t.boolean "is_spam", default: false, null: false
    t.bigint "original_topic_id"
    t.datetime "merged_at"
    t.boolean "allow_voting", default: false, null: false
    t.integer "total_score", default: 0, null: false
    t.decimal "percentage_score", default: "0.0", null: false
    t.integer "total_votes", default: 0, null: false
    t.integer "up_votes", default: 0, null: false
    t.integer "down_votes", default: 0, null: false
    t.integer "meh_votes", default: 0, null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower(body) gin_trgm_ops", name: "index_forum_posts_on_lower_body_trgm", using: :gin
    t.index "to_tsvector('english'::regconfig, body)", name: "index_forum_posts_on_to_tsvector_english_body", using: :gin
    t.index ["creator_id"], name: "index_forum_posts_on_creator_id"
    t.index ["original_topic_id"], name: "index_forum_posts_on_original_topic_id"
    t.index ["topic_id"], name: "index_forum_posts_on_topic_id"
  end

  create_table "forum_topic_statuses", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "forum_topic_id", null: false
    t.datetime "subscription_last_read_at"
    t.boolean "subscription", default: false, null: false
    t.boolean "mute", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["forum_topic_id"], name: "index_forum_topic_statuses_on_forum_topic_id"
    t.index ["user_id"], name: "index_forum_topic_statuses_on_user_id"
  end

  create_table "forum_topics", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "updater_id", null: false
    t.string "title", null: false
    t.integer "response_count", default: 0, null: false
    t.boolean "is_sticky", default: false, null: false
    t.boolean "is_locked", default: false, null: false
    t.boolean "is_hidden", default: false, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "category_id", default: 0, null: false
    t.inet "creator_ip_addr", null: false
    t.datetime "last_post_created_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.bigint "merge_target_id"
    t.datetime "merged_at"
    t.inet "updater_ip_addr", null: false
    t.text "lock_reason"
    t.datetime "last_bumped_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.index "lower((title)::text) gin_trgm_ops", name: "index_forum_topics_on_lower_title_trgm", using: :gin
    t.index "to_tsvector('english'::regconfig, (title)::text)", name: "index_forum_topics_on_to_tsvector_english_title", using: :gin
    t.index ["creator_id"], name: "index_forum_topics_on_creator_id"
    t.index ["is_sticky", "last_bumped_at"], name: "index_forum_topics_on_is_sticky_and_last_bumped_at"
    t.index ["is_sticky", "updated_at"], name: "index_forum_topics_on_is_sticky_and_updated_at"
    t.index ["last_bumped_at"], name: "index_forum_topics_on_last_bumped_at"
    t.index ["merge_target_id"], name: "index_forum_topics_on_merge_target_id"
    t.index ["updated_at"], name: "index_forum_topics_on_updated_at"
  end

  create_table "good_job_batches", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.jsonb "serialized_properties"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_discard"
    t.text "callback_queue_name"
    t.integer "callback_priority"
    t.datetime "enqueued_at"
    t.datetime "discarded_at"
    t.datetime "finished_at"
    t.datetime "jobs_finished_at"
  end

  create_table "good_job_executions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "active_job_id", null: false
    t.text "job_class"
    t.text "queue_name"
    t.jsonb "serialized_params"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.text "error"
    t.integer "error_event", limit: 2
    t.text "error_backtrace", array: true
    t.uuid "process_id"
    t.interval "duration"
    t.index ["active_job_id", "created_at"], name: "index_good_job_executions_on_active_job_id_and_created_at"
    t.index ["process_id", "created_at"], name: "index_good_job_executions_on_process_id_and_created_at"
  end

  create_table "good_job_processes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "state"
    t.integer "lock_type", limit: 2
  end

  create_table "good_job_settings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "key"
    t.jsonb "value"
    t.index ["key"], name: "index_good_job_settings_on_key", unique: true
  end

  create_table "good_jobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.text "queue_name"
    t.integer "priority"
    t.jsonb "serialized_params"
    t.datetime "scheduled_at"
    t.datetime "performed_at"
    t.datetime "finished_at"
    t.text "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "active_job_id"
    t.text "concurrency_key"
    t.text "cron_key"
    t.uuid "retried_good_job_id"
    t.datetime "cron_at"
    t.uuid "batch_id"
    t.uuid "batch_callback_id"
    t.boolean "is_discrete"
    t.integer "executions_count"
    t.text "job_class"
    t.integer "error_event", limit: 2
    t.text "labels", array: true
    t.uuid "locked_by_id"
    t.datetime "locked_at"
    t.integer "lock_type", limit: 2
    t.index ["active_job_id", "created_at"], name: "index_good_jobs_on_active_job_id_and_created_at"
    t.index ["batch_callback_id"], name: "index_good_jobs_on_batch_callback_id", where: "(batch_callback_id IS NOT NULL)"
    t.index ["batch_id"], name: "index_good_jobs_on_batch_id", where: "(batch_id IS NOT NULL)"
    t.index ["concurrency_key", "created_at"], name: "index_good_jobs_on_concurrency_key_and_created_at"
    t.index ["concurrency_key"], name: "index_good_jobs_on_concurrency_key_when_unfinished", where: "(finished_at IS NULL)"
    t.index ["created_at"], name: "index_good_jobs_on_created_at"
    t.index ["cron_key", "created_at"], name: "index_good_jobs_on_cron_key_and_created_at_cond", where: "(cron_key IS NOT NULL)"
    t.index ["cron_key", "cron_at"], name: "index_good_jobs_on_cron_key_and_cron_at_cond", unique: true, where: "(cron_key IS NOT NULL)"
    t.index ["finished_at"], name: "index_good_jobs_jobs_on_finished_at_only", where: "(finished_at IS NOT NULL)"
    t.index ["finished_at"], name: "index_good_jobs_on_discarded", order: :desc, where: "((finished_at IS NOT NULL) AND (error IS NOT NULL))"
    t.index ["id"], name: "index_good_jobs_on_unfinished_or_errored", where: "((finished_at IS NULL) OR (error IS NOT NULL))"
    t.index ["job_class"], name: "index_good_jobs_on_job_class"
    t.index ["labels"], name: "index_good_jobs_on_labels", where: "(labels IS NOT NULL)", using: :gin
    t.index ["locked_by_id"], name: "index_good_jobs_on_locked_by_id", where: "(locked_by_id IS NOT NULL)"
    t.index ["priority", "created_at"], name: "index_good_job_jobs_for_candidate_lookup", where: "(finished_at IS NULL)"
    t.index ["priority", "created_at"], name: "index_good_jobs_jobs_on_priority_created_at_when_unfinished", order: { priority: "DESC NULLS LAST" }, where: "(finished_at IS NULL)"
    t.index ["priority", "scheduled_at", "id"], name: "index_good_jobs_for_candidate_dequeue_unlocked", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["priority", "scheduled_at", "id"], name: "index_good_jobs_on_priority_scheduled_at_unfinished", where: "(finished_at IS NULL)"
    t.index ["priority", "scheduled_at"], name: "index_good_jobs_on_priority_scheduled_at_unfinished_unlocked", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["queue_name", "scheduled_at", "id"], name: "index_good_jobs_on_queue_name_priority_scheduled_at_unfinished", where: "(finished_at IS NULL)"
    t.index ["queue_name", "scheduled_at"], name: "index_good_jobs_on_queue_name_and_scheduled_at", where: "(finished_at IS NULL)"
    t.index ["queue_name"], name: "index_good_jobs_on_queue_name"
    t.index ["scheduled_at", "queue_name"], name: "index_good_jobs_on_scheduled_at_and_queue_name"
    t.index ["scheduled_at"], name: "index_good_jobs_on_scheduled_at", where: "(finished_at IS NULL)"
  end

  create_table "help_pages", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "name", null: false
    t.string "related", default: "", null: false
    t.string "title", default: "", null: false
    t.bigint "wiki_page_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["creator_id"], name: "index_help_pages_on_creator_id"
    t.index ["name"], name: "index_help_pages_on_name", unique: true
    t.index ["updater_id"], name: "index_help_pages_on_updater_id"
    t.index ["wiki_page_id"], name: "index_help_pages_on_wiki_page_id"
  end

  create_table "idempotency_tokens", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "resource_type", null: false
    t.string "token", null: false
    t.datetime "consumed_at"
    t.datetime "expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token"], name: "index_idempotency_tokens_on_token", unique: true
    t.index ["user_id"], name: "index_idempotency_tokens_on_user_id"
  end

  create_table "ip_bans", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "ip_addr", null: false
    t.text "reason", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "creator_ip_addr", null: false
    t.index ["ip_addr"], name: "index_ip_bans_on_ip_addr", unique: true
  end

  create_table "linked_accounts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "provider", null: false
    t.string "uid", null: false
    t.string "display_name"
    t.jsonb "data", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["provider", "uid"], name: "index_linked_accounts_on_provider_and_uid", unique: true
    t.index ["user_id", "provider"], name: "index_linked_accounts_on_user_id_and_provider", unique: true
    t.index ["user_id"], name: "index_linked_accounts_on_user_id"
  end

  create_table "mascot_media_assets", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "media_metadata_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "checksum", limit: 32
    t.string "md5", limit: 32
    t.string "file_ext", limit: 4
    t.boolean "is_animated_png"
    t.boolean "is_animated_gif"
    t.integer "file_size"
    t.integer "image_width"
    t.integer "image_height"
    t.decimal "duration"
    t.integer "framecount"
    t.string "pixel_hash", limit: 32
    t.string "status", default: "pending", null: false
    t.string "status_message"
    t.integer "last_chunk_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_animated_webp"
    t.index ["checksum"], name: "index_mascot_media_assets_on_checksum"
    t.index ["creator_id"], name: "index_mascot_media_assets_on_creator_id"
    t.index ["md5"], name: "index_mascot_media_assets_on_md5", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["media_metadata_id"], name: "index_mascot_media_assets_on_media_metadata_id"
    t.index ["pixel_hash"], name: "index_mascot_media_assets_on_pixel_hash"
  end

  create_table "mascots", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.string "display_name", null: false
    t.string "background_color", null: false
    t.string "artist_url", null: false
    t.string "artist_name", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "available_on", default: [], null: false, array: true
    t.boolean "hide_anonymous", default: false, null: false
    t.bigint "mascot_media_asset_id"
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower((display_name)::text)", name: "index_mascots_on_lower_display_name", unique: true
    t.index ["creator_id"], name: "index_mascots_on_creator_id"
    t.index ["mascot_media_asset_id"], name: "index_mascots_on_mascot_media_asset_id"
    t.index ["updater_id"], name: "index_mascots_on_updater_id"
  end

  create_table "media_metadata", force: :cascade do |t|
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "mod_actions", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.text "action", null: false
    t.json "values", default: {}, null: false
    t.bigint "subject_id"
    t.string "subject_type"
    t.inet "creator_ip_addr", null: false
    t.index ["action"], name: "index_mod_actions_on_action"
  end

  create_table "news_updates", force: :cascade do |t|
    t.text "message", null: false
    t.bigint "creator_id", null: false
    t.bigint "updater_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "creator_ip_addr", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["created_at"], name: "index_news_updates_on_created_at"
  end

  create_table "note_versions", force: :cascade do |t|
    t.bigint "note_id", null: false
    t.bigint "post_id", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.integer "x", null: false
    t.integer "y", null: false
    t.integer "width", null: false
    t.integer "height", null: false
    t.boolean "is_active", default: true, null: false
    t.text "body", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "version", null: false
    t.index ["created_at"], name: "index_note_versions_on_created_at"
    t.index ["note_id"], name: "index_note_versions_on_note_id"
    t.index ["post_id"], name: "index_note_versions_on_post_id"
    t.index ["updater_id", "post_id"], name: "index_note_versions_on_updater_id_and_post_id"
    t.index ["updater_ip_addr"], name: "index_note_versions_on_updater_ip_addr"
  end

  create_table "notes", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "post_id", null: false
    t.integer "x", null: false
    t.integer "y", null: false
    t.integer "width", null: false
    t.integer "height", null: false
    t.boolean "is_active", default: true, null: false
    t.text "body", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "version", default: 0, null: false
    t.inet "creator_ip_addr", null: false
    t.index "lower(body) gin_trgm_ops", name: "index_notes_on_lower_body_trgm", using: :gin
    t.index "to_tsvector('english'::regconfig, body)", name: "index_notes_on_to_tsvector_english_body", using: :gin
    t.index ["creator_id", "post_id"], name: "index_notes_on_creator_id_and_post_id"
    t.index ["post_id", "is_active"], name: "index_notes_on_post_id_and_is_active"
    t.index ["post_id"], name: "index_notes_on_post_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.integer "category", default: 0, null: false
    t.json "data", default: {}, null: false
    t.boolean "is_read", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "oauth_access_grants", force: :cascade do |t|
    t.bigint "resource_owner_id", null: false
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.integer "expires_in", null: false
    t.text "redirect_uri", null: false
    t.text "scopes", default: "", null: false
    t.datetime "revoked_at"
    t.string "code_challenge"
    t.string "code_challenge_method"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["application_id"], name: "index_oauth_access_grants_on_application_id"
    t.index ["resource_owner_id"], name: "index_oauth_access_grants_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_grants_on_token", unique: true
  end

  create_table "oauth_access_tokens", force: :cascade do |t|
    t.bigint "resource_owner_id"
    t.bigint "application_id", null: false
    t.string "token", null: false
    t.string "refresh_token"
    t.integer "expires_in"
    t.text "scopes"
    t.datetime "revoked_at"
    t.string "previous_refresh_token", default: "", null: false
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["application_id"], name: "index_oauth_access_tokens_on_application_id"
    t.index ["refresh_token"], name: "index_oauth_access_tokens_on_refresh_token", unique: true
    t.index ["resource_owner_id"], name: "index_oauth_access_tokens_on_resource_owner_id"
    t.index ["token"], name: "index_oauth_access_tokens_on_token", unique: true
  end

  create_table "oauth_applications", force: :cascade do |t|
    t.string "name", null: false
    t.string "uid", null: false
    t.string "secret", null: false
    t.text "redirect_uri", null: false
    t.text "scopes", default: "", null: false
    t.boolean "confidential", default: true, null: false
    t.string "owner_type"
    t.bigint "owner_id"
    t.text "description"
    t.string "homepage_url"
    t.integer "minimum_user_level", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_type", "owner_id"], name: "index_oauth_applications_on_owner"
    t.index ["uid"], name: "index_oauth_applications_on_uid", unique: true
  end

  create_table "oauth_openid_requests", force: :cascade do |t|
    t.bigint "access_grant_id", null: false
    t.string "nonce", null: false
    t.index ["access_grant_id"], name: "index_oauth_openid_requests_on_access_grant_id"
  end

  create_table "passkeys", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "external_id", null: false
    t.text "public_key", null: false
    t.bigint "sign_count", default: 0, null: false
    t.string "label", default: "", null: false
    t.datetime "last_used_at", precision: nil
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_id"], name: "index_passkeys_on_external_id", unique: true
    t.index ["user_id"], name: "index_passkeys_on_user_id"
  end

  create_table "pool_versions", force: :cascade do |t|
    t.bigint "pool_id", null: false
    t.bigint "post_ids", default: [], null: false, array: true
    t.bigint "added_post_ids", default: [], null: false, array: true
    t.bigint "removed_post_ids", default: [], null: false, array: true
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.text "description", null: false
    t.boolean "description_changed", default: false, null: false
    t.text "name", default: "", null: false
    t.boolean "name_changed", default: false, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "is_ongoing", default: true, null: false
    t.integer "version", default: 1, null: false
    t.boolean "is_ongoing_changed", default: false, null: false
    t.string "category", null: false
    t.boolean "category_changed", default: false, null: false
    t.index ["pool_id"], name: "index_pool_versions_on_pool_id"
    t.index ["updater_id"], name: "index_pool_versions_on_updater_id"
    t.index ["updater_ip_addr"], name: "index_pool_versions_on_updater_ip_addr"
  end

  create_table "pools", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "creator_id", null: false
    t.text "description", default: "", null: false
    t.boolean "is_ongoing", default: true, null: false
    t.bigint "post_ids", default: [], null: false, array: true
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "artist_names", default: [], null: false, array: true
    t.bigint "cover_post_id"
    t.inet "creator_ip_addr", null: false
    t.string "category", default: "series", null: false
    t.boolean "is_indexing", default: false, null: false
    t.index "lower((name)::text) gin_trgm_ops", name: "index_pools_on_name_trgm", using: :gin
    t.index "lower((name)::text)", name: "index_pools_on_lower_name", unique: true
    t.index ["cover_post_id"], name: "index_pools_on_cover_post_id"
    t.index ["creator_id"], name: "index_pools_on_creator_id"
    t.index ["name"], name: "index_pools_on_name"
    t.index ["post_ids"], name: "index_pools_on_post_ids", using: :gin
    t.index ["updated_at"], name: "index_pools_on_updated_at"
  end

  create_table "post_appeals", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "reason", default: "", null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["creator_id", "post_id"], name: "index_post_appeals_on_creator_id_and_post_id", unique: true
    t.index ["creator_id"], name: "index_post_appeals_on_creator_id"
    t.index ["post_id", "status"], name: "index_post_appeals_on_post_id_and_status"
    t.index ["post_id"], name: "index_post_appeals_on_post_id"
    t.index ["updater_id"], name: "index_post_appeals_on_updater_id"
  end

  create_table "post_approvals", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "post_id", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "user_ip_addr", null: false
    t.index ["post_id"], name: "index_post_approvals_on_post_id"
    t.index ["user_id"], name: "index_post_approvals_on_user_id"
  end

  create_table "post_deletion_reasons", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.string "reason", null: false
    t.string "title"
    t.string "prompt"
    t.integer "order", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower((prompt)::text)", name: "index_post_deletion_reasons_on_lower_prompt", unique: true, where: "((title)::text <> ''::text)"
    t.index "lower((reason)::text)", name: "index_post_deletion_reasons_on_lower_reason", unique: true
    t.index "lower((title)::text)", name: "index_post_deletion_reasons_on_lower_title", unique: true, where: "((title)::text <> ''::text)"
    t.index ["creator_id"], name: "index_post_deletion_reasons_on_creator_id"
    t.index ["order"], name: "index_post_deletion_reasons_on_order", unique: true
    t.index ["updater_id"], name: "index_post_deletion_reasons_on_updater_id"
  end

  create_table "post_deletions", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "deleter_id", null: false
    t.inet "deleter_ip_addr", null: false
    t.bigint "undeleter_id"
    t.inet "undeleter_ip_addr"
    t.text "reason", null: false
    t.boolean "is_undeleted", default: false, null: false
    t.bigint "source_post_flag_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "undeleted_at"
    t.index "to_tsvector('english'::regconfig, reason)", name: "index_post_deletions_on_reason_tsvector", using: :gin
    t.index ["created_at"], name: "index_post_deletions_on_created_at"
    t.index ["deleter_id"], name: "index_post_deletions_on_deleter_id"
    t.index ["deleter_ip_addr"], name: "index_post_deletions_on_deleter_ip_addr"
    t.index ["post_id"], name: "index_post_deletions_on_active_post_id", unique: true, where: "(is_undeleted = false)"
    t.index ["post_id"], name: "index_post_deletions_on_post_id"
    t.index ["source_post_flag_id"], name: "index_post_deletions_on_source_post_flag_id", unique: true
    t.index ["undeleter_id"], name: "index_post_deletions_on_undeleter_id"
  end

  create_table "post_disapprovals", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "post_id", null: false
    t.string "reason", null: false
    t.text "message", default: "", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "user_ip_addr", null: false
    t.index ["post_id", "user_id"], name: "index_post_disapprovals_on_post_id_and_user_id", unique: true
    t.index ["post_id"], name: "index_post_disapprovals_on_post_id"
    t.index ["user_id"], name: "index_post_disapprovals_on_user_id"
  end

  create_table "post_events", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "post_id", null: false
    t.integer "action", null: false
    t.jsonb "extra_data", null: false
    t.datetime "created_at", precision: nil, null: false
    t.inet "creator_ip_addr", null: false
    t.index ["creator_id"], name: "index_post_events_on_creator_id"
    t.index ["post_id"], name: "index_post_events_on_post_id"
  end

  create_table "post_flag_reasons", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "name", null: false
    t.string "reason", null: false
    t.text "text", default: "", null: false
    t.boolean "require_explanation", default: false, null: false
    t.boolean "require_parent", default: false, null: false
    t.integer "order", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((reason)::text)", name: "index_post_flag_reasons_on_lower_reason", unique: true
    t.index ["creator_id"], name: "index_post_flag_reasons_on_creator_id"
    t.index ["name"], name: "index_post_flag_reasons_on_name", unique: true
    t.index ["order"], name: "index_post_flag_reasons_on_order", unique: true
    t.index ["updater_id"], name: "index_post_flag_reasons_on_updater_id"
  end

  create_table "post_flags", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.text "reason", null: false
    t.boolean "is_resolved", default: false, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "note"
    t.index "to_tsvector('english'::regconfig, reason)", name: "index_post_flags_on_reason_tsvector", using: :gin
    t.index ["creator_id"], name: "index_post_flags_on_creator_id"
    t.index ["creator_ip_addr"], name: "index_post_flags_on_creator_ip_addr"
    t.index ["post_id"], name: "index_post_flags_on_post_id"
  end

  create_table "post_replacement_media_assets", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "media_metadata_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "checksum", limit: 32
    t.string "md5", limit: 32
    t.string "file_ext", limit: 4
    t.boolean "is_animated_png"
    t.boolean "is_animated_gif"
    t.integer "file_size"
    t.integer "image_width"
    t.integer "image_height"
    t.decimal "duration"
    t.integer "framecount"
    t.string "pixel_hash", limit: 32
    t.string "status", default: "pending", null: false
    t.string "status_message"
    t.string "storage_id", null: false
    t.integer "last_chunk_id", default: 0, null: false
    t.jsonb "generated_variants", default: [], null: false
    t.jsonb "variants_data", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_animated_webp"
    t.index ["checksum"], name: "index_post_replacement_media_assets_on_checksum"
    t.index ["creator_id"], name: "index_post_replacement_media_assets_on_creator_id"
    t.index ["md5"], name: "index_post_replacement_media_assets_on_md5"
    t.index ["media_metadata_id"], name: "index_post_replacement_media_assets_on_media_metadata_id"
    t.index ["pixel_hash"], name: "index_post_replacement_media_assets_on_pixel_hash"
    t.index ["storage_id"], name: "index_post_replacement_media_assets_on_storage_id", unique: true
  end

  create_table "post_replacement_rejection_reasons", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.string "reason", null: false
    t.integer "order", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower((reason)::text)", name: "index_post_replacement_rejection_reasons_on_lower_reason", unique: true
    t.index ["creator_id"], name: "index_post_replacement_rejection_reasons_on_creator_id"
    t.index ["order"], name: "index_post_replacement_rejection_reasons_on_order", unique: true
    t.index ["updater_id"], name: "index_post_replacement_rejection_reasons_on_updater_id"
  end

  create_table "post_replacements", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "post_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "approver_id"
    t.string "source", default: "", null: false
    t.string "file_name"
    t.string "status", default: "uploading", null: false
    t.string "reason", null: false
    t.bigint "uploader_id_on_approve"
    t.boolean "penalize_uploader_on_approve"
    t.bigint "rejector_id"
    t.string "rejection_reason", default: "", null: false
    t.jsonb "previous_details"
    t.bigint "post_replacement_media_asset_id"
    t.integer "sequence_number", null: false
    t.index ["creator_id"], name: "index_post_replacements_on_creator_id"
    t.index ["post_id", "sequence_number"], name: "index_post_replacements_on_post_id_and_sequence_number", unique: true
    t.index ["post_id", "status"], name: "index_post_replacements_on_post_id_and_status"
    t.index ["post_id"], name: "index_post_replacements_on_post_id"
    t.index ["post_replacement_media_asset_id"], name: "index_post_replacements_on_post_replacement_media_asset_id"
    t.index ["rejector_id"], name: "index_post_replacements_on_rejector_id"
  end

  create_table "post_set_maintainers", force: :cascade do |t|
    t.bigint "post_set_id", null: false
    t.bigint "user_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
  end

  create_table "post_set_versions", force: :cascade do |t|
    t.bigint "post_set_id"
    t.bigint "updater_id"
    t.inet "updater_ip_addr", null: false
    t.integer "post_ids", default: [], null: false, array: true
    t.integer "added_post_ids", default: [], null: false, array: true
    t.integer "removed_post_ids", default: [], null: false, array: true
    t.string "name", null: false
    t.boolean "name_changed", null: false
    t.string "shortname", null: false
    t.boolean "shortname_changed", null: false
    t.text "description", null: false
    t.boolean "description_changed", null: false
    t.boolean "is_public", null: false
    t.boolean "is_public_changed", null: false
    t.boolean "transfer_on_delete", null: false
    t.boolean "transfer_on_delete_changed", null: false
    t.integer "maintainer_ids", default: [], null: false, array: true
    t.integer "added_maintainer_ids", default: [], null: false, array: true
    t.integer "removed_maintainer_ids", default: [], null: false, array: true
    t.integer "version", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["post_set_id"], name: "index_post_set_versions_on_post_set_id"
    t.index ["updater_id"], name: "index_post_set_versions_on_updater_id"
  end

  create_table "post_sets", force: :cascade do |t|
    t.string "name", null: false
    t.string "shortname", null: false
    t.text "description", default: "", null: false
    t.boolean "is_public", default: false, null: false
    t.boolean "transfer_on_delete", default: false, null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "post_ids", default: [], null: false, array: true
    t.integer "post_count", default: 0, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.boolean "is_indexing", default: false, null: false
    t.index "lower((name)::text)", name: "index_post_sets_on_lower_name", unique: true
    t.index "lower((shortname)::text)", name: "index_post_sets_on_lower_shortname", unique: true
    t.index ["post_ids"], name: "index_post_sets_on_post_ids", using: :gin
    t.index ["updater_id"], name: "index_post_sets_on_updater_id"
  end

  create_table "post_versions", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.text "tags", null: false
    t.text "added_tags", default: [], null: false, array: true
    t.text "removed_tags", default: [], null: false, array: true
    t.text "locked_tags", default: "", null: false
    t.text "added_locked_tags", default: [], null: false, array: true
    t.text "removed_locked_tags", default: [], null: false, array: true
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "rating", limit: 1, null: false
    t.boolean "rating_changed", default: false, null: false
    t.bigint "parent_id"
    t.boolean "parent_changed", default: false, null: false
    t.text "source", default: "", null: false
    t.boolean "source_changed", default: false, null: false
    t.text "description", default: "", null: false
    t.boolean "description_changed", default: false, null: false
    t.integer "version", default: 1, null: false
    t.string "reason"
    t.text "original_tags", default: "", null: false
    t.jsonb "character_groups", default: [], null: false
    t.index ["post_id"], name: "index_post_versions_on_post_id"
    t.index ["updated_at"], name: "index_post_versions_on_updated_at"
    t.index ["updater_id"], name: "index_post_versions_on_updater_id"
    t.index ["updater_ip_addr"], name: "index_post_versions_on_updater_ip_addr"
  end

  create_table "post_votes", force: :cascade do |t|
    t.bigint "post_id", null: false
    t.bigint "user_id", null: false
    t.integer "score", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "user_ip_addr", null: false
    t.boolean "is_locked", default: false, null: false
    t.index ["post_id"], name: "index_post_votes_on_post_id"
    t.index ["score"], name: "index_post_votes_on_score"
    t.index ["user_id", "post_id"], name: "index_post_votes_on_user_id_and_post_id", unique: true
    t.index ["user_id"], name: "index_post_votes_on_user_id"
  end

  create_table "posts", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil
    t.integer "up_score", default: 0, null: false
    t.integer "down_score", default: 0, null: false
    t.integer "score", default: 0, null: false
    t.string "source", null: false
    t.string "rating", limit: 1, default: "q", null: false
    t.boolean "is_note_locked", default: false, null: false
    t.boolean "is_rating_locked", default: false, null: false
    t.boolean "is_status_locked", default: false, null: false
    t.boolean "is_pending", default: false, null: false
    t.boolean "is_flagged", default: false, null: false
    t.boolean "is_deleted", default: false, null: false
    t.bigint "uploader_id", null: false
    t.inet "uploader_ip_addr", null: false
    t.bigint "approver_id"
    t.text "fav_string", default: "", null: false
    t.datetime "last_noted_at", precision: nil
    t.datetime "last_comment_bumped_at", precision: nil
    t.integer "fav_count", default: 0, null: false
    t.text "tag_string", default: "", null: false
    t.integer "tag_count", default: 0, null: false
    t.bigint "parent_id"
    t.boolean "has_children", default: false, null: false
    t.datetime "last_commented_at", precision: nil
    t.boolean "has_active_children", default: false, null: false
    t.bigint "bit_flags", default: 0, null: false
    t.text "locked_tags", default: "", null: false
    t.text "description", default: "", null: false
    t.integer "comment_count", default: 0, null: false
    t.bigserial "change_seq", null: false
    t.string "bg_color"
    t.boolean "is_comment_disabled", default: false, null: false
    t.text "original_tag_string", default: "", null: false
    t.boolean "is_comment_locked", default: false, null: false
    t.string "qtags", default: [], null: false, array: true
    t.string "upload_url"
    t.string "vote_string", default: "", null: false
    t.integer "thumbnail_frame"
    t.integer "min_edit_level", default: 10, null: false
    t.string "typed_tag_string", default: "", null: false
    t.bigint "upload_media_asset_id"
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.boolean "is_appealed", default: false, null: false
    t.boolean "is_unlisted", default: false, null: false
    t.boolean "is_in_progress", default: false, null: false
    t.jsonb "character_groups", default: [], null: false
    t.bigint "pool_ids", default: [], null: false, array: true
    t.bigint "public_set_ids", default: [], null: false, array: true
    t.bigint "private_set_ids", default: [], null: false, array: true
    t.jsonb "tag_category_data", default: {}, null: false
    t.integer "public_comment_count", default: 0, null: false
    t.index "lower(locked_tags) gin_trgm_ops", name: "index_posts_on_lower_locked_tags_gin_trgm_ops", using: :gin
    t.index "string_to_array(tag_string, ' '::text)", name: "index_posts_on_string_to_array_tag_string", using: :gin
    t.index ["change_seq"], name: "index_posts_on_change_seq", unique: true
    t.index ["created_at"], name: "index_posts_on_created_at"
    t.index ["id"], name: "index_posts_on_id"
    t.index ["is_flagged"], name: "index_posts_on_is_flagged", where: "(is_flagged = true)"
    t.index ["is_pending"], name: "index_posts_on_is_pending", where: "(is_pending = true)"
    t.index ["parent_id"], name: "index_posts_on_parent_id"
    t.index ["pool_ids"], name: "index_posts_on_pool_ids", using: :gin
    t.index ["private_set_ids"], name: "index_posts_on_private_set_ids", using: :gin
    t.index ["public_set_ids"], name: "index_posts_on_public_set_ids", using: :gin
    t.index ["updater_id"], name: "index_posts_on_updater_id"
    t.index ["upload_media_asset_id"], name: "index_posts_on_upload_media_asset_id"
    t.index ["uploader_id"], name: "index_posts_on_uploader_id"
    t.index ["uploader_ip_addr"], name: "index_posts_on_uploader_ip_addr"
  end

  create_table "quick_rules", force: :cascade do |t|
    t.bigint "rule_id"
    t.string "reason", null: false
    t.string "header"
    t.integer "order", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["creator_id"], name: "index_quick_rules_on_creator_id"
    t.index ["order"], name: "index_quick_rules_on_order", unique: true
    t.index ["rule_id"], name: "index_quick_rules_on_rule_id"
    t.index ["updater_id"], name: "index_quick_rules_on_updater_id"
  end

  create_table "rule_categories", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "updater_id", null: false
    t.string "name", null: false
    t.integer "order", null: false
    t.string "anchor", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.inet "creator_ip_addr", null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower((name)::text)", name: "index_rule_categories_on_lower_name", unique: true
    t.index ["creator_id"], name: "index_rule_categories_on_creator_id"
    t.index ["order"], name: "index_rule_categories_on_order", unique: true
    t.index ["updater_id"], name: "index_rule_categories_on_updater_id"
  end

  create_table "rules", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "updater_id", null: false
    t.bigint "category_id", null: false
    t.string "name", null: false
    t.text "description", null: false
    t.integer "order", null: false
    t.string "anchor", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.inet "creator_ip_addr", null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower((name)::text)", name: "index_rules_on_lower_name", unique: true
    t.index ["category_id"], name: "index_rules_on_category_id"
    t.index ["creator_id"], name: "index_rules_on_creator_id"
    t.index ["order", "category_id"], name: "index_rules_on_order_and_category_id", unique: true
    t.index ["updater_id"], name: "index_rules_on_updater_id"
  end

  create_table "site_assets", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "site_media_asset_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_site_assets_on_creator_id"
    t.index ["name"], name: "index_site_assets_on_name", unique: true
    t.index ["site_media_asset_id"], name: "index_site_assets_on_site_media_asset_id"
    t.index ["updater_id"], name: "index_site_assets_on_updater_id"
  end

  create_table "site_media_assets", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "creator_id", null: false
    t.bigint "media_metadata_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "checksum", limit: 32
    t.string "md5", limit: 32
    t.string "file_ext", limit: 4
    t.boolean "is_animated_png"
    t.boolean "is_animated_gif"
    t.boolean "is_animated_webp"
    t.integer "file_size"
    t.integer "image_width"
    t.integer "image_height"
    t.decimal "duration"
    t.integer "framecount"
    t.string "pixel_hash", limit: 32
    t.string "status", default: "pending", null: false
    t.string "status_message"
    t.integer "last_chunk_id", default: 0, null: false
    t.jsonb "generated_variants", default: [], null: false
    t.jsonb "variants_data", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["checksum"], name: "index_site_media_assets_on_checksum"
    t.index ["creator_id"], name: "index_site_media_assets_on_creator_id"
    t.index ["md5"], name: "index_site_media_assets_on_md5"
    t.index ["media_metadata_id"], name: "index_site_media_assets_on_media_metadata_id"
    t.index ["pixel_hash"], name: "index_site_media_assets_on_pixel_hash"
  end

  create_table "staff_audit_logs", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "action", default: "unknown_action", null: false
    t.json "values", default: "{}", null: false
    t.inet "user_ip_addr", null: false
    t.index ["user_id"], name: "index_staff_audit_logs_on_user_id"
  end

  create_table "staff_file_media_assets", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "media_metadata_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "checksum", limit: 32
    t.string "md5", limit: 32
    t.string "file_ext"
    t.boolean "is_animated_png"
    t.boolean "is_animated_gif"
    t.boolean "is_animated_webp"
    t.integer "file_size"
    t.integer "image_width"
    t.integer "image_height"
    t.decimal "duration"
    t.integer "framecount"
    t.string "pixel_hash", limit: 32
    t.string "status", default: "pending", null: false
    t.string "status_message"
    t.integer "last_chunk_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["checksum"], name: "index_staff_file_media_assets_on_checksum"
    t.index ["creator_id"], name: "index_staff_file_media_assets_on_creator_id"
    t.index ["md5"], name: "index_staff_file_media_assets_on_md5", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["media_metadata_id"], name: "index_staff_file_media_assets_on_media_metadata_id"
    t.index ["pixel_hash"], name: "index_staff_file_media_assets_on_pixel_hash"
  end

  create_table "staff_files", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.bigint "staff_file_media_asset_id", null: false
    t.string "original_filename", null: false
    t.string "title", null: false
    t.text "description", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_staff_files_on_creator_id"
    t.index ["staff_file_media_asset_id"], name: "index_staff_files_on_staff_file_media_asset_id"
    t.index ["updater_id"], name: "index_staff_files_on_updater_id"
  end

  create_table "staff_notes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "creator_id", null: false
    t.string "body", null: false
    t.boolean "is_deleted", default: false, null: false
    t.bigint "updater_id", null: false
    t.inet "creator_ip_addr", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["creator_id"], name: "index_staff_notes_on_creator_id"
    t.index ["updater_id"], name: "index_staff_notes_on_updater_id"
    t.index ["user_id"], name: "index_staff_notes_on_user_id"
  end

  create_table "staff_wiki_refs", force: :cascade do |t|
    t.bigint "staff_wiki_id", null: false
    t.string "related_type", null: false
    t.bigint "related_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["related_type", "related_id"], name: "index_staff_wiki_refs_on_related"
    t.index ["staff_wiki_id", "related_type", "related_id"], name: "idx_on_staff_wiki_id_related_type_related_id_358941dda0", unique: true
  end

  create_table "staff_wiki_versions", force: :cascade do |t|
    t.bigint "staff_wiki_id", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "title", null: false
    t.text "body", default: "", null: false
    t.string "reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["staff_wiki_id"], name: "index_staff_wiki_versions_on_staff_wiki_id"
    t.index ["updater_id"], name: "index_staff_wiki_versions_on_updater_id"
  end

  create_table "staff_wikis", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.bigint "claimant_id"
    t.string "title", null: false
    t.text "body", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((title)::text)", name: "index_staff_wikis_on_lower_title", unique: true
    t.index ["claimant_id"], name: "index_staff_wikis_on_claimant_id"
    t.index ["creator_id"], name: "index_staff_wikis_on_creator_id"
    t.index ["updater_id"], name: "index_staff_wikis_on_updater_id"
  end

  create_table "tag_aliases", force: :cascade do |t|
    t.string "antecedent_name", null: false
    t.string "consequent_name", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.text "status", default: "pending", null: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.integer "post_count", default: 0, null: false
    t.bigint "approver_id"
    t.bigint "forum_post_id"
    t.bigint "forum_topic_id"
    t.text "reason", default: "", null: false
    t.jsonb "undo_data", default: [], null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["antecedent_name"], name: "index_tag_aliases_on_antecedent_name"
    t.index ["antecedent_name"], name: "index_tag_aliases_on_antecedent_name_pattern", opclass: :text_pattern_ops
    t.index ["consequent_name"], name: "index_tag_aliases_on_consequent_name"
    t.index ["forum_post_id"], name: "index_tag_aliases_on_forum_post_id"
    t.index ["post_count"], name: "index_tag_aliases_on_post_count"
    t.index ["updater_id"], name: "index_tag_aliases_on_updater_id"
  end

  create_table "tag_categories", id: :integer, default: nil, force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "name", null: false
    t.string "aliases", default: [], null: false, array: true
    t.string "header", null: false
    t.string "display", null: false
    t.string "color", null: false
    t.string "color_alt", null: false
    t.integer "format_limit"
    t.string "format_string"
    t.string "format_exclusion", default: [], null: false, array: true
    t.string "format_regex"
    t.string "suffixes", default: [], null: false, array: true
    t.integer "format_position"
    t.integer "position"
    t.integer "min_level", default: 0, null: false
    t.boolean "is_default", default: false, null: false
    t.boolean "is_deleted", default: false, null: false
    t.integer "tag_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "lower((name)::text)", name: "index_tag_categories_on_lower_name", unique: true, where: "(NOT is_deleted)"
    t.index ["creator_id"], name: "index_tag_categories_on_creator_id"
    t.index ["is_default"], name: "index_tag_categories_on_is_default", unique: true, where: "is_default"
    t.index ["updater_id"], name: "index_tag_categories_on_updater_id"
    t.unique_constraint ["position"], deferrable: :deferred, name: "tag_categories_position_unique"
  end

  create_table "tag_followers", force: :cascade do |t|
    t.bigint "tag_id", null: false
    t.bigint "user_id", null: false
    t.bigint "last_post_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["last_post_id"], name: "index_tag_followers_on_last_post_id"
    t.index ["tag_id"], name: "index_tag_followers_on_tag_id"
    t.index ["user_id"], name: "index_tag_followers_on_user_id"
  end

  create_table "tag_implications", force: :cascade do |t|
    t.string "antecedent_name", null: false
    t.string "consequent_name", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.text "status", default: "pending", null: false
    t.datetime "created_at", precision: nil
    t.datetime "updated_at", precision: nil
    t.bigint "approver_id"
    t.bigint "forum_post_id"
    t.bigint "forum_topic_id"
    t.text "descendant_names", default: [], array: true
    t.text "reason", default: "", null: false
    t.jsonb "undo_data", default: [], null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["antecedent_name"], name: "index_tag_implications_on_antecedent_name"
    t.index ["consequent_name"], name: "index_tag_implications_on_consequent_name"
    t.index ["forum_post_id"], name: "index_tag_implications_on_forum_post_id"
    t.index ["updater_id"], name: "index_tag_implications_on_updater_id"
  end

  create_table "tag_rel_undos", force: :cascade do |t|
    t.string "tag_rel_type"
    t.bigint "tag_rel_id"
    t.json "undo_data"
    t.boolean "applied", default: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tag_rel_type", "tag_rel_id"], name: "index_tag_rel_undos_on_tag_rel_type_and_tag_rel_id"
  end

  create_table "tag_versions", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.integer "category_id", null: false
    t.boolean "is_locked", null: false
    t.bigint "tag_id", null: false
    t.bigint "updater_id", null: false
    t.string "reason", default: "", null: false
    t.boolean "is_deprecated", null: false
    t.inet "updater_ip_addr", null: false
    t.boolean "prevent_group_tagging", null: false
    t.index ["tag_id"], name: "index_tag_versions_on_tag_id"
    t.index ["updater_id"], name: "index_tag_versions_on_updater_id"
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", null: false
    t.integer "post_count", default: 0, null: false
    t.integer "category_id", limit: 2, null: false
    t.text "related_tags"
    t.datetime "related_tags_updated_at", precision: nil
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.boolean "is_locked", default: false, null: false
    t.integer "follower_count", default: 0, null: false
    t.boolean "is_deprecated", default: false, null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.boolean "prevent_group_tagging", default: false, null: false
    t.index "regexp_replace((name)::text, '([a-z0-9])[a-z0-9'']*($|[^a-z0-9'']+)'::text, '\\1'::text, 'g'::text) gin_trgm_ops", name: "index_tags_on_name_prefix", using: :gin
    t.index ["creator_id"], name: "index_tags_on_creator_id"
    t.index ["name"], name: "index_tags_on_name", unique: true
    t.index ["name"], name: "index_tags_on_name_pattern", opclass: :text_pattern_ops
    t.index ["name"], name: "index_tags_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "takedowns", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "creator_id"
    t.inet "creator_ip_addr", null: false
    t.bigint "approver_id"
    t.string "status", default: "pending", null: false
    t.string "vericode", null: false
    t.string "source", default: "", null: false
    t.string "email", null: false
    t.text "reason", default: "", null: false
    t.boolean "reason_hidden", default: false, null: false
    t.text "notes", default: "none", null: false
    t.text "instructions", default: "", null: false
    t.text "post_ids", default: "", null: false
    t.text "del_post_ids", default: "", null: false
    t.integer "post_count", default: 0, null: false
    t.bigint "updater_id"
    t.inet "updater_ip_addr"
    t.inet "approver_ip_addr"
    t.index ["updater_id"], name: "index_takedowns_on_updater_id"
  end

  create_table "ticket_messages", force: :cascade do |t|
    t.bigint "ticket_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_ticket_messages_on_creator_id"
    t.index ["ticket_id"], name: "index_ticket_messages_on_ticket_id"
  end

  create_table "tickets", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "status", default: "pending", null: false
    t.string "reason"
    t.bigint "handler_id"
    t.bigint "claimant_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "accused_id"
    t.string "model_type", null: false
    t.bigint "model_id", null: false
    t.string "report_type", default: "report", null: false
    t.inet "handler_ip_addr"
    t.boolean "is_locked", default: false, null: false
  end

  create_table "upload_media_assets", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.bigint "media_metadata_id", null: false
    t.inet "creator_ip_addr", null: false
    t.string "checksum", limit: 32
    t.string "md5", limit: 32
    t.string "file_ext", limit: 4
    t.boolean "is_animated_png"
    t.boolean "is_animated_gif"
    t.integer "file_size"
    t.integer "image_width"
    t.integer "image_height"
    t.decimal "duration"
    t.integer "framecount"
    t.string "pixel_hash", limit: 32
    t.integer "last_chunk_id", default: 0, null: false
    t.string "status", default: "pending", null: false
    t.string "status_message"
    t.jsonb "generated_variants", default: [], null: false
    t.jsonb "variants_data", default: [], null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "is_animated_webp"
    t.index ["checksum"], name: "index_upload_media_assets_on_checksum"
    t.index ["creator_id"], name: "index_upload_media_assets_on_creator_id"
    t.index ["md5"], name: "index_upload_media_assets_on_md5", unique: true, where: "((status)::text = 'active'::text)"
    t.index ["media_metadata_id"], name: "index_upload_media_assets_on_media_metadata_id"
    t.index ["pixel_hash"], name: "index_upload_media_assets_on_pixel_hash"
  end

  create_table "upload_whitelists", force: :cascade do |t|
    t.string "pattern", null: false
    t.string "note"
    t.string "reason"
    t.boolean "allowed", default: true, null: false
    t.boolean "hidden", default: false, null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.index ["creator_id"], name: "index_upload_whitelists_on_creator_id"
    t.index ["pattern"], name: "index_upload_whitelists_on_pattern", unique: true
    t.index ["updater_id"], name: "index_upload_whitelists_on_updater_id"
  end

  create_table "uploader_buttons", force: :cascade do |t|
    t.bigint "section_id", null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "name", null: false
    t.string "tag", null: false
    t.integer "row", default: 1, null: false
    t.integer "position", default: 0, null: false
    t.string "shown_when", default: [], null: false, array: true
    t.string "shown_when_mode", default: "any", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_uploader_buttons_on_creator_id"
    t.index ["section_id"], name: "index_uploader_buttons_on_section_id"
    t.index ["tag"], name: "index_uploader_buttons_on_tag", unique: true
    t.index ["updater_id"], name: "index_uploader_buttons_on_updater_id"
  end

  create_table "uploader_sections", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "kind", null: false
    t.string "key", null: false
    t.string "label", null: false
    t.text "hint", default: "", null: false
    t.string "placeholder", default: "", null: false
    t.string "requirement", default: "none", null: false
    t.boolean "show_in_compact_mode", default: false, null: false
    t.boolean "is_enabled", default: true, null: false
    t.integer "position", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_uploader_sections_on_creator_id"
    t.index ["key"], name: "index_uploader_sections_on_key", unique: true
    t.index ["updater_id"], name: "index_uploader_sections_on_updater_id"
    t.unique_constraint ["position"], deferrable: :deferred, name: "uploader_sections_position_unique"
  end

  create_table "uploads", force: :cascade do |t|
    t.text "source"
    t.string "rating", limit: 1, null: false
    t.bigint "uploader_id", null: false
    t.inet "uploader_ip_addr", null: false
    t.text "tag_string", null: false
    t.text "backtrace"
    t.bigint "post_id"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "parent_id"
    t.text "description", default: "", null: false
    t.string "direct_url"
    t.bigint "upload_media_asset_id"
    t.index ["source"], name: "index_uploads_on_source"
    t.index ["upload_media_asset_id"], name: "index_uploads_on_upload_media_asset_id"
    t.index ["uploader_id"], name: "index_uploads_on_uploader_id"
    t.index ["uploader_ip_addr"], name: "index_uploads_on_uploader_ip_addr"
  end

  create_table "user_approvals", force: :cascade do |t|
    t.bigint "updater_id"
    t.bigint "user_id", null: false
    t.string "status", default: "pending", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.inet "updater_ip_addr"
    t.index ["updater_id"], name: "index_user_approvals_on_updater_id"
    t.index ["user_id"], name: "index_user_approvals_on_user_id"
  end

  create_table "user_blocks", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "target_id", null: false
    t.boolean "hide_comments", default: false, null: false
    t.boolean "hide_forum_topics", default: false, null: false
    t.boolean "hide_forum_posts", default: false, null: false
    t.boolean "disable_messages", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "suppress_mentions", default: false, null: false
    t.index ["target_id", "user_id"], name: "index_user_blocks_on_target_id_and_user_id", unique: true
    t.index ["target_id"], name: "index_user_blocks_on_target_id"
    t.index ["user_id"], name: "index_user_blocks_on_user_id"
  end

  create_table "user_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "user_session_id"
    t.integer "category", null: false
    t.inet "user_ip_addr", null: false
    t.string "session_id", null: false
    t.string "user_agent"
    t.jsonb "metadata", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_user_events_on_category"
    t.index ["session_id"], name: "index_user_events_on_session_id"
    t.index ["user_agent"], name: "index_user_events_on_user_agent"
    t.index ["user_id"], name: "index_user_events_on_user_id"
    t.index ["user_ip_addr"], name: "index_user_events_on_user_ip_addr"
    t.index ["user_session_id"], name: "index_user_events_on_user_session_id"
  end

  create_table "user_feedbacks", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "creator_id", null: false
    t.string "category", null: false
    t.text "body", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.inet "creator_ip_addr", null: false
    t.bigint "updater_id", null: false
    t.boolean "is_deleted", default: false, null: false
    t.inet "updater_ip_addr", null: false
    t.index "lower(body) gin_trgm_ops", name: "index_user_feedback_on_lower_body_trgm", using: :gin
    t.index "to_tsvector('english'::regconfig, body)", name: "index_user_feedback_on_to_tsvector_english_body", using: :gin
    t.index ["created_at"], name: "index_user_feedbacks_on_created_at"
    t.index ["creator_id"], name: "index_user_feedbacks_on_creator_id"
    t.index ["creator_ip_addr"], name: "index_user_feedbacks_on_creator_ip_addr"
    t.index ["user_id"], name: "index_user_feedbacks_on_user_id"
  end

  create_table "user_name_change_requests", force: :cascade do |t|
    t.string "status", default: "pending", null: false
    t.bigint "user_id", null: false
    t.bigint "approver_id"
    t.string "original_name", null: false
    t.string "desired_name", null: false
    t.text "change_reason", default: "", null: false
    t.text "rejection_reason"
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "creator_id", null: false
    t.inet "creator_ip_addr", null: false
    t.index ["creator_id"], name: "index_user_name_change_requests_on_creator_id"
    t.index ["original_name"], name: "index_user_name_change_requests_on_original_name"
    t.index ["user_id"], name: "index_user_name_change_requests_on_user_id"
  end

  create_table "user_password_reset_nonces", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "user_id", null: false
  end

  create_table "user_sessions", force: :cascade do |t|
    t.inet "created_ip", null: false
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "secret_digest", null: false
    t.boolean "remember", default: false, null: false
    t.inet "last_ip", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.string "revoked_reason"
    t.index ["created_ip"], name: "index_user_sessions_on_created_ip"
    t.index ["expires_at"], name: "index_user_sessions_on_expires_at"
    t.index ["last_ip"], name: "index_user_sessions_on_last_ip"
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
  end

  create_table "user_text_versions", force: :cascade do |t|
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.bigint "user_id", null: false
    t.string "about_text", null: false
    t.string "artinfo_text", null: false
    t.string "blacklist_text", null: false
    t.integer "version", default: 1, null: false
    t.string "text_changes", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.index ["updater_id"], name: "index_user_text_versions_on_updater_id"
    t.index ["user_id"], name: "index_user_text_versions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil
    t.string "name", null: false
    t.string "password_hash", null: false
    t.string "email"
    t.integer "level", default: 10, null: false
    t.integer "base_upload_limit", default: 10, null: false
    t.datetime "last_logged_in_at", precision: nil
    t.datetime "last_forum_read_at", precision: nil
    t.text "recent_tags"
    t.integer "comment_threshold", default: -2, null: false
    t.string "default_image_size", default: "large", null: false
    t.text "favorite_tags"
    t.text "blacklisted_tags", default: ""
    t.string "time_zone", default: "Central Time (US & Canada)", null: false
    t.text "bcrypt_password_hash"
    t.integer "per_page", default: 100, null: false
    t.text "custom_style", default: "", null: false
    t.bigint "bit_prefs", default: 0, null: false
    t.inet "last_ip_addr"
    t.integer "unread_dmail_count", default: 0, null: false
    t.text "profile_about", default: "", null: false
    t.text "profile_artinfo", default: "", null: false
    t.bigint "avatar_id"
    t.integer "post_count", default: 0, null: false
    t.integer "post_deleted_count", default: 0, null: false
    t.integer "post_update_count", default: 0, null: false
    t.integer "post_flag_count", default: 0, null: false
    t.integer "favorite_count", default: 0, null: false
    t.integer "wiki_update_count", default: 0, null: false
    t.integer "note_update_count", default: 0, null: false
    t.integer "forum_post_count", default: 0, null: false
    t.integer "comment_count", default: 0, null: false
    t.integer "pool_update_count", default: 0, null: false
    t.integer "set_count", default: 0, null: false
    t.integer "artist_update_count", default: 0, null: false
    t.integer "own_post_replaced_count", default: 0, null: false
    t.integer "own_post_replaced_penalize_count", default: 0, null: false
    t.integer "post_replacement_rejected_count", default: 0, null: false
    t.integer "ticket_count", default: 0, null: false
    t.string "title"
    t.integer "unread_notification_count", default: 0, null: false
    t.integer "followed_tag_count", default: 0, null: false
    t.string "mfa_secret"
    t.datetime "mfa_last_used_at"
    t.string "backup_codes", array: true
    t.integer "post_appealed_count", default: 0
    t.string "upload_notifications", default: [], null: false, array: true
    t.integer "post_vote_count", default: 0, null: false
    t.integer "comment_vote_count", default: 0, null: false
    t.integer "forum_post_vote_count", default: 0, null: false
    t.integer "character_update_count", default: 0, null: false
    t.integer "set_update_count", default: 0, null: false
    t.string "webauthn_id"
    t.string "email_verification_key"
    t.index "lower((email)::text)", name: "index_user_lower_email"
    t.index "lower((name)::text)", name: "index_users_on_name", unique: true
    t.index "lower(profile_about) gin_trgm_ops", name: "index_users_on_lower_profile_about_trgm", using: :gin
    t.index "lower(profile_artinfo) gin_trgm_ops", name: "index_users_on_lower_profile_artinfo_trgm", using: :gin
    t.index "to_tsvector('english'::regconfig, profile_about)", name: "index_users_on_to_tsvector_english_profile_about", using: :gin
    t.index "to_tsvector('english'::regconfig, profile_artinfo)", name: "index_users_on_to_tsvector_english_profile_artinfo", using: :gin
    t.index ["email"], name: "index_users_on_email"
    t.index ["id"], name: "index_users_on_bit_prefs_can_approve_posts_false", where: "((bit_prefs & (256)::bigint) = 0)"
    t.index ["id"], name: "index_users_on_bit_prefs_can_approve_posts_true", where: "((bit_prefs & (256)::bigint) = 256)"
    t.index ["id"], name: "index_users_on_bit_prefs_can_manage_aibur_false", where: "((bit_prefs & (4194304)::bigint) = 0)"
    t.index ["id"], name: "index_users_on_bit_prefs_can_manage_aibur_true", where: "((bit_prefs & (4194304)::bigint) = 4194304)"
    t.index ["id"], name: "index_users_on_bit_prefs_enable_privacy_mode_false", where: "((bit_prefs & (32)::bigint) = 0)"
    t.index ["id"], name: "index_users_on_bit_prefs_enable_privacy_mode_true", where: "((bit_prefs & (32)::bigint) = 32)"
    t.index ["id"], name: "index_users_on_bit_prefs_unrestricted_uploads_false", where: "((bit_prefs & (512)::bigint) = 0)"
    t.index ["id"], name: "index_users_on_bit_prefs_unrestricted_uploads_true", where: "((bit_prefs & (512)::bigint) = 512)"
    t.index ["last_ip_addr"], name: "index_users_on_last_ip_addr", where: "(last_ip_addr IS NOT NULL)"
  end

  create_table "wiki_page_versions", force: :cascade do |t|
    t.bigint "wiki_page_id", null: false
    t.bigint "updater_id", null: false
    t.inet "updater_ip_addr", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.string "reason"
    t.string "parent"
    t.integer "protection_level"
    t.bigint "merged_from_id"
    t.string "merged_from_title"
    t.bigint "featured_posts", default: [], null: false, array: true
    t.index ["created_at"], name: "index_wiki_page_versions_on_created_at"
    t.index ["merged_from_id"], name: "index_wiki_page_versions_on_merged_from_id"
    t.index ["updater_ip_addr"], name: "index_wiki_page_versions_on_updater_ip_addr"
    t.index ["wiki_page_id"], name: "index_wiki_page_versions_on_wiki_page_id"
  end

  create_table "wiki_pages", force: :cascade do |t|
    t.bigint "creator_id", null: false
    t.string "title", null: false
    t.text "body", null: false
    t.datetime "created_at", precision: nil, null: false
    t.datetime "updated_at", precision: nil, null: false
    t.bigint "updater_id", null: false
    t.string "parent"
    t.integer "protection_level"
    t.inet "creator_ip_addr", null: false
    t.inet "updater_ip_addr", null: false
    t.bigint "featured_posts", default: [], null: false, array: true
    t.index "lower((title)::text) gin_trgm_ops", name: "index_wiki_pages_on_lower_title_trgm", using: :gin
    t.index "lower(body) gin_trgm_ops", name: "index_wiki_pages_on_lower_body_trgm", using: :gin
    t.index "to_tsvector('english'::regconfig, body)", name: "index_wiki_pages_on_to_tsvector_english_body", using: :gin
    t.index ["title"], name: "index_wiki_pages_on_title", unique: true
    t.index ["title"], name: "index_wiki_pages_on_title_pattern", opclass: :text_pattern_ops
    t.index ["updated_at"], name: "index_wiki_pages_on_updated_at"
  end

  add_foreign_key "api_keys", "users"
  add_foreign_key "archive_import_items", "archive_imports"
  add_foreign_key "archive_import_items", "posts", on_delete: :nullify
  add_foreign_key "archive_import_subscriptions", "users", column: "creator_id"
  add_foreign_key "archive_imports", "archive_import_subscriptions", column: "subscription_id", on_delete: :nullify
  add_foreign_key "archive_imports", "users", column: "creator_id"
  add_foreign_key "artist_urls", "artists"
  add_foreign_key "artist_versions", "artists"
  add_foreign_key "artist_versions", "users", column: "linked_user_id"
  add_foreign_key "artist_versions", "users", column: "updater_id"
  add_foreign_key "artists", "users", column: "creator_id"
  add_foreign_key "artists", "users", column: "linked_user_id"
  add_foreign_key "artists", "users", column: "updater_id"
  add_foreign_key "audio_track_media_assets", "media_metadata", column: "media_metadata_id"
  add_foreign_key "audio_track_media_assets", "users", column: "creator_id"
  add_foreign_key "audio_tracks", "audio_track_media_assets"
  add_foreign_key "audio_tracks", "posts"
  add_foreign_key "audio_tracks", "users", column: "approver_id"
  add_foreign_key "audio_tracks", "users", column: "creator_id"
  add_foreign_key "audio_tracks", "users", column: "rejector_id"
  add_foreign_key "automod_rules", "users", column: "creator_id"
  add_foreign_key "automod_rules", "users", column: "updater_id"
  add_foreign_key "avoid_posting_versions", "avoid_postings"
  add_foreign_key "avoid_posting_versions", "users", column: "updater_id"
  add_foreign_key "avoid_postings", "tags"
  add_foreign_key "avoid_postings", "users", column: "creator_id"
  add_foreign_key "avoid_postings", "users", column: "updater_id"
  add_foreign_key "bans", "users"
  add_foreign_key "bans", "users", column: "creator_id"
  add_foreign_key "bans", "users", column: "updater_id"
  add_foreign_key "bulk_update_request_imports", "forum_topics"
  add_foreign_key "bulk_update_request_imports", "users", column: "creator_id"
  add_foreign_key "bulk_update_request_imports", "users", column: "updater_id"
  add_foreign_key "bulk_update_request_versions", "bulk_update_requests"
  add_foreign_key "bulk_update_request_versions", "users", column: "updater_id"
  add_foreign_key "bulk_update_requests", "forum_posts", on_delete: :nullify
  add_foreign_key "bulk_update_requests", "forum_topics", on_delete: :nullify
  add_foreign_key "bulk_update_requests", "users", column: "approver_id"
  add_foreign_key "bulk_update_requests", "users", column: "creator_id"
  add_foreign_key "bulk_update_requests", "users", column: "updater_id"
  add_foreign_key "comment_votes", "comments"
  add_foreign_key "comment_votes", "users"
  add_foreign_key "comments", "posts"
  add_foreign_key "comments", "users", column: "creator_id"
  add_foreign_key "comments", "users", column: "updater_id"
  add_foreign_key "comments", "users", column: "warning_user_id"
  add_foreign_key "destroyed_posts", "users", column: "destroyer_id"
  add_foreign_key "destroyed_posts", "users", column: "uploader_id"
  add_foreign_key "dmail_filters", "users"
  add_foreign_key "dmails", "dmails", column: "parent_id"
  add_foreign_key "dmails", "users", column: "from_id"
  add_foreign_key "dmails", "users", column: "respond_to_id"
  add_foreign_key "dmails", "users", column: "to_id"
  add_foreign_key "domain_icon_media_assets", "media_metadata", column: "media_metadata_id"
  add_foreign_key "domain_icon_media_assets", "users", column: "creator_id"
  add_foreign_key "domain_icons", "domain_icon_media_assets"
  add_foreign_key "domain_icons", "users", column: "creator_id"
  add_foreign_key "domain_icons", "users", column: "updater_id"
  add_foreign_key "edit_histories", "users", column: "updater_id"
  add_foreign_key "email_blacklists", "users", column: "creator_id"
  add_foreign_key "exception_logs", "users"
  add_foreign_key "favorites", "posts"
  add_foreign_key "favorites", "users"
  add_foreign_key "forum_categories", "users", column: "creator_id"
  add_foreign_key "forum_categories", "users", column: "updater_id"
  add_foreign_key "forum_category_visits", "forum_categories"
  add_foreign_key "forum_category_visits", "users"
  add_foreign_key "forum_post_votes", "forum_posts"
  add_foreign_key "forum_post_votes", "users"
  add_foreign_key "forum_posts", "forum_topics", column: "topic_id"
  add_foreign_key "forum_posts", "users", column: "creator_id"
  add_foreign_key "forum_posts", "users", column: "updater_id"
  add_foreign_key "forum_posts", "users", column: "warning_user_id"
  add_foreign_key "forum_topic_statuses", "forum_topics"
  add_foreign_key "forum_topic_statuses", "users"
  add_foreign_key "forum_topics", "forum_categories", column: "category_id"
  add_foreign_key "forum_topics", "users", column: "creator_id"
  add_foreign_key "forum_topics", "users", column: "updater_id"
  add_foreign_key "help_pages", "users", column: "creator_id"
  add_foreign_key "help_pages", "users", column: "updater_id"
  add_foreign_key "help_pages", "wiki_pages"
  add_foreign_key "idempotency_tokens", "users"
  add_foreign_key "ip_bans", "users", column: "creator_id"
  add_foreign_key "linked_accounts", "users"
  add_foreign_key "mascot_media_assets", "media_metadata", column: "media_metadata_id"
  add_foreign_key "mascot_media_assets", "users", column: "creator_id"
  add_foreign_key "mascots", "mascot_media_assets"
  add_foreign_key "mascots", "users", column: "creator_id"
  add_foreign_key "mascots", "users", column: "updater_id"
  add_foreign_key "mod_actions", "users", column: "creator_id"
  add_foreign_key "news_updates", "users", column: "creator_id"
  add_foreign_key "news_updates", "users", column: "updater_id"
  add_foreign_key "note_versions", "notes"
  add_foreign_key "note_versions", "posts"
  add_foreign_key "note_versions", "users", column: "updater_id"
  add_foreign_key "notes", "posts"
  add_foreign_key "notes", "users", column: "creator_id"
  add_foreign_key "notifications", "users"
  add_foreign_key "oauth_access_grants", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_grants", "users", column: "resource_owner_id"
  add_foreign_key "oauth_access_tokens", "oauth_applications", column: "application_id"
  add_foreign_key "oauth_access_tokens", "users", column: "resource_owner_id"
  add_foreign_key "oauth_openid_requests", "oauth_access_grants", column: "access_grant_id", on_delete: :cascade
  add_foreign_key "passkeys", "users"
  add_foreign_key "pool_versions", "pools"
  add_foreign_key "pool_versions", "users", column: "updater_id"
  add_foreign_key "pools", "posts", column: "cover_post_id"
  add_foreign_key "pools", "users", column: "creator_id"
  add_foreign_key "post_appeals", "posts"
  add_foreign_key "post_appeals", "users", column: "creator_id"
  add_foreign_key "post_appeals", "users", column: "updater_id"
  add_foreign_key "post_approvals", "posts"
  add_foreign_key "post_approvals", "users"
  add_foreign_key "post_deletion_reasons", "users", column: "creator_id"
  add_foreign_key "post_deletion_reasons", "users", column: "updater_id"
  add_foreign_key "post_deletions", "posts"
  add_foreign_key "post_deletions", "users", column: "deleter_id"
  add_foreign_key "post_deletions", "users", column: "undeleter_id"
  add_foreign_key "post_disapprovals", "posts"
  add_foreign_key "post_disapprovals", "users"
  add_foreign_key "post_events", "users", column: "creator_id"
  add_foreign_key "post_flag_reasons", "users", column: "creator_id"
  add_foreign_key "post_flag_reasons", "users", column: "updater_id"
  add_foreign_key "post_flags", "posts"
  add_foreign_key "post_flags", "users", column: "creator_id"
  add_foreign_key "post_replacement_media_assets", "media_metadata", column: "media_metadata_id"
  add_foreign_key "post_replacement_media_assets", "users", column: "creator_id"
  add_foreign_key "post_replacement_rejection_reasons", "users", column: "creator_id"
  add_foreign_key "post_replacement_rejection_reasons", "users", column: "updater_id"
  add_foreign_key "post_replacements", "post_replacement_media_assets"
  add_foreign_key "post_replacements", "posts"
  add_foreign_key "post_replacements", "users", column: "approver_id"
  add_foreign_key "post_replacements", "users", column: "creator_id"
  add_foreign_key "post_replacements", "users", column: "rejector_id"
  add_foreign_key "post_replacements", "users", column: "uploader_id_on_approve"
  add_foreign_key "post_set_maintainers", "post_sets"
  add_foreign_key "post_set_maintainers", "users"
  add_foreign_key "post_set_versions", "post_sets"
  add_foreign_key "post_set_versions", "users", column: "updater_id"
  add_foreign_key "post_sets", "users", column: "creator_id"
  add_foreign_key "post_sets", "users", column: "updater_id"
  add_foreign_key "post_versions", "posts"
  add_foreign_key "post_versions", "users", column: "updater_id"
  add_foreign_key "post_votes", "posts"
  add_foreign_key "post_votes", "users"
  add_foreign_key "posts", "upload_media_assets"
  add_foreign_key "posts", "users", column: "approver_id"
  add_foreign_key "posts", "users", column: "updater_id"
  add_foreign_key "posts", "users", column: "uploader_id"
  add_foreign_key "quick_rules", "rules"
  add_foreign_key "quick_rules", "users", column: "creator_id"
  add_foreign_key "quick_rules", "users", column: "updater_id"
  add_foreign_key "rule_categories", "users", column: "creator_id"
  add_foreign_key "rule_categories", "users", column: "updater_id"
  add_foreign_key "rules", "rule_categories", column: "category_id"
  add_foreign_key "rules", "users", column: "creator_id"
  add_foreign_key "rules", "users", column: "updater_id"
  add_foreign_key "site_assets", "site_media_assets"
  add_foreign_key "site_assets", "users", column: "creator_id"
  add_foreign_key "site_assets", "users", column: "updater_id"
  add_foreign_key "site_media_assets", "media_metadata", column: "media_metadata_id"
  add_foreign_key "site_media_assets", "users", column: "creator_id"
  add_foreign_key "staff_audit_logs", "users"
  add_foreign_key "staff_file_media_assets", "media_metadata", column: "media_metadata_id"
  add_foreign_key "staff_file_media_assets", "users", column: "creator_id"
  add_foreign_key "staff_files", "staff_file_media_assets"
  add_foreign_key "staff_files", "users", column: "creator_id"
  add_foreign_key "staff_files", "users", column: "updater_id"
  add_foreign_key "staff_notes", "users"
  add_foreign_key "staff_notes", "users", column: "creator_id"
  add_foreign_key "staff_notes", "users", column: "updater_id"
  add_foreign_key "staff_wiki_refs", "staff_wikis", on_delete: :cascade
  add_foreign_key "staff_wiki_versions", "staff_wikis", on_delete: :cascade
  add_foreign_key "staff_wiki_versions", "users", column: "updater_id"
  add_foreign_key "staff_wikis", "users", column: "claimant_id"
  add_foreign_key "staff_wikis", "users", column: "creator_id"
  add_foreign_key "staff_wikis", "users", column: "updater_id"
  add_foreign_key "tag_aliases", "forum_posts", on_delete: :nullify
  add_foreign_key "tag_aliases", "forum_topics", on_delete: :nullify
  add_foreign_key "tag_aliases", "users", column: "approver_id"
  add_foreign_key "tag_aliases", "users", column: "creator_id"
  add_foreign_key "tag_aliases", "users", column: "updater_id"
  add_foreign_key "tag_categories", "users", column: "creator_id"
  add_foreign_key "tag_categories", "users", column: "updater_id"
  add_foreign_key "tag_followers", "posts", column: "last_post_id"
  add_foreign_key "tag_followers", "tags"
  add_foreign_key "tag_followers", "users"
  add_foreign_key "tag_implications", "forum_posts", on_delete: :nullify
  add_foreign_key "tag_implications", "forum_topics", on_delete: :nullify
  add_foreign_key "tag_implications", "users", column: "approver_id"
  add_foreign_key "tag_implications", "users", column: "creator_id"
  add_foreign_key "tag_implications", "users", column: "updater_id"
  add_foreign_key "tag_versions", "tags"
  add_foreign_key "tag_versions", "users", column: "updater_id"
  add_foreign_key "tags", "users", column: "creator_id"
  add_foreign_key "takedowns", "users", column: "approver_id"
  add_foreign_key "takedowns", "users", column: "creator_id"
  add_foreign_key "takedowns", "users", column: "updater_id"
  add_foreign_key "ticket_messages", "tickets"
  add_foreign_key "ticket_messages", "users", column: "creator_id"
  add_foreign_key "tickets", "users", column: "accused_id"
  add_foreign_key "tickets", "users", column: "creator_id"
  add_foreign_key "tickets", "users", column: "handler_id"
  add_foreign_key "upload_media_assets", "media_metadata", column: "media_metadata_id"
  add_foreign_key "upload_media_assets", "users", column: "creator_id"
  add_foreign_key "upload_whitelists", "users", column: "creator_id"
  add_foreign_key "upload_whitelists", "users", column: "updater_id"
  add_foreign_key "uploader_buttons", "uploader_sections", column: "section_id", on_delete: :cascade
  add_foreign_key "uploader_buttons", "users", column: "creator_id"
  add_foreign_key "uploader_buttons", "users", column: "updater_id"
  add_foreign_key "uploader_sections", "users", column: "creator_id"
  add_foreign_key "uploader_sections", "users", column: "updater_id"
  add_foreign_key "uploads", "posts"
  add_foreign_key "uploads", "upload_media_assets"
  add_foreign_key "uploads", "users", column: "uploader_id"
  add_foreign_key "user_approvals", "users"
  add_foreign_key "user_approvals", "users", column: "updater_id"
  add_foreign_key "user_blocks", "users"
  add_foreign_key "user_blocks", "users", column: "target_id"
  add_foreign_key "user_events", "user_sessions", on_delete: :nullify
  add_foreign_key "user_events", "users"
  add_foreign_key "user_feedbacks", "users"
  add_foreign_key "user_feedbacks", "users", column: "creator_id"
  add_foreign_key "user_feedbacks", "users", column: "updater_id"
  add_foreign_key "user_name_change_requests", "users"
  add_foreign_key "user_name_change_requests", "users", column: "approver_id"
  add_foreign_key "user_name_change_requests", "users", column: "creator_id"
  add_foreign_key "user_password_reset_nonces", "users"
  add_foreign_key "user_sessions", "users", on_delete: :cascade
  add_foreign_key "user_text_versions", "users"
  add_foreign_key "user_text_versions", "users", column: "updater_id"
  add_foreign_key "users", "posts", column: "avatar_id"
  add_foreign_key "wiki_page_versions", "users", column: "updater_id"
  add_foreign_key "wiki_page_versions", "wiki_pages"
  add_foreign_key "wiki_pages", "users", column: "creator_id"
  add_foreign_key "wiki_pages", "users", column: "updater_id"
end
