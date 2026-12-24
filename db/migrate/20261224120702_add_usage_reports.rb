# frozen_string_literal: true

class AddUsageReports < ActiveRecord::Migration[8.1]
  before { admin_config_override! }
  after { AdminConfig.delete_cache }

  def change
    add_column(:admin_config, :enable_usage_reports, :boolean, default: true, null: false)
    # only ever has one row
    create_table(:usage_report_states) do |t|
      t.string(:secret, null: false)
      t.datetime(:notice_dismissed_at)
      t.datetime(:last_sent_at)
      t.timestamps
    end
  end
end
