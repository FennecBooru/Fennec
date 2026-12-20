# frozen_string_literal: true

class StaffFile < ApplicationRecord
  # before has_media_asset, so the asset knows the name before the file is passed to it
  before_validation(:set_file_details, on: :create)

  has_media_asset(:staff_file_media_asset)
  belongs_to_user(:creator, ip: true, clones: :updater)
  belongs_to_user(:updater, ip: true)
  resolvable(:destroyer)
  attr_reader(:direct_url) # required for the media asset shared code

  validates(:file, presence: true, on: :create)
  # duplicates aren't errors on the asset
  validate(:validate_status, on: :create)
  validates(:title, presence: true, length: { maximum: 100 })
  validates(:description, length: { maximum: 10_000 })

  after_create { self.file = nil }
  after_create(:log_create)
  after_update(:log_update, if: -> { saved_change_to_title? || saved_change_to_description? })
  after_destroy(:log_destroy)
  after_destroy { staff_file_media_asset.destroy }

  def set_file_details
    return if file.blank?
    self.original_filename = file.try(:original_filename).presence || File.basename(file.path)
    self.title = original_filename if title.blank?
    return if staff_file_media_asset.nil?
    staff_file_media_asset.original_filename = original_filename
    staff_file_media_asset.creator = creator if staff_file_media_asset.creator.blank?
  end

  def log_create
    StaffAuditLog.log!(creator, :staff_file_create, target_id: id, title: original_filename)
  end

  def log_update
    StaffAuditLog.log!(updater, :staff_file_update, target_id: id, title: original_filename)
  end

  def log_destroy
    StaffAuditLog.log!(destroyer, :staff_file_delete, target_id: id, title: original_filename)
  end

  module SearchMethods
    def query_dsl
      super
        .field(:title, ilike: true)
        .field(:original_filename, ilike: true)
        .field(:description_matches, :description)
        .custom(:file_ext, ->(q, v) { q.joins(:staff_file_media_asset).where(staff_file_media_assets: { file_ext: v.downcase }) })
        .association(:creator)
    end

    def apply_order(params)
      order_with({ original_filename: { "staff_files.original_filename": :asc } }, params[:order])
    end
  end

  extend(SearchMethods)
  include(FileMethods)

  openapi_schema do
    field(:file_url, :string)
    field(:md5, :string)
    field(:file_ext, :string)
    field(:file_size, :integer)
  end

  def apionly_file_url
    file_url(user: CurrentUser.user)
  end

  def self.available_includes
    %i[creator]
  end
end
