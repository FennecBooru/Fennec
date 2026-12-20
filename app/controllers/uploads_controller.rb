# frozen_string_literal: true

class UploadsController < ApplicationController
  before_action(:ensure_uploads_enabled, only: %i[new create])
  respond_to(:html, :json)
  content_security_policy(only: [:new]) do |p|
    p.img_src(:self, :data, :blob, "*")
    p.media_src(:self, :data, :blob, "*")
  end

  openapi("Search Uploads") do
    search(Upload)
    returns([Upload])
  end
  def index
    # TODO: this route has many performance issues and needs to be revised
    @uploads = authorize(Upload).html_includes(request, :post, :uploader, :upload_media_asset)
                                .search_current(search_params(Upload))
                                .paginate(params[:page], limit: params[:limit])
    respond_with(@uploads)
  end

  openapi("Get Upload") do
    returns(Upload)
    errors(403, 404)
  end
  def show
    @upload = authorize(Upload.find(params[:id]))
    respond_with(@upload) do |format|
      format.html do
        if @upload.active? && @upload.post_id
          redirect_to(post_path(@upload.post_id))
        end
      end
    end
  end

  def new
    @upload = authorize(Upload.new_with_current(:uploader))
    if CurrentUser.can_upload_with_reason == :REJ_UPLOAD_NEWBIE
      return access_denied("You cannot upload during your first three days.")
    end
    respond_with(@upload)
  end

  openapi("Create Upload", "Either file, direct_url, or the checksum of a file to send in chunks is required.") do
    body(Upload, multipart: true) do
      field(:file, :file)
      field(:checksum, :string, "The MD5 of the file, for sending it in chunks.")
      field(:upload_media_asset_attributes, :object) { field(:checksum, :string, "The MD5 of the file, for sending it in chunks.") }
      field(:as_in_progress, :boolean)
      field(:locked_tags, :string)
      field(:locked_rating, :boolean)
      field(:ungrouped_tag_string, :string, "The tags that aren't in a character group.")
      field(:character_groups_attributes, :string)
    end
    returns(:object, "When the upload was done") do
      field(:success, :boolean, enum: [true])
      field(:location, :string)
      field(:post_id, :integer)
    end
    returns(:object, "When the file is sent in chunks, see media assets", status: 202) do
      field(:success, :boolean, enum: [true])
      field(:id, :integer)
      field(:media_asset_id, :integer)
    end
    returns(:object, "When it failed, or the file is a duplicate", status: 412) do
      field(:success, :boolean, enum: [false])
      field(:reason, :string, enum: %w[invalid duplicate])
      field(:message, :string, required: false)
      field(:location, :string, "The duplicate post.", required: false)
      field(:post_id, :integer, "The duplicate post.", required: false)
    end
    errors(403)
  end
  def create
    @upload = authorize(Upload.new_with_current(:uploader, permitted_attributes(Upload)))
    @upload.save
    if @upload.invalid?
      flash.now[:notice] = @upload.errors.full_messages.join("; ")
      return render(json: { success: false, reason: "invalid", message: @upload.errors.full_messages.join("; ") }, status: :precondition_failed)
    end
    return render(json: { success: true, id: @upload.id, media_asset_id: @upload.media_asset_id }, status: :accepted) unless @upload.is_direct?
    respond_after_upload
  end

  openapi("Get Upload Settings", "What the uploader needs for you.", login: true) do
    param(:post_id, :integer, "For replacing this post.")
    returns(:object) do
      field(:user_id, :integer)
      UploadSettings::ATTRIBUTES.each { |name| field(name, :any) }
    end
  end
  def settings
    authorize(Upload)
    @post = Post.find(params[:post_id]) if params[:post_id].present?
    @settings = UploadSettings.new(CurrentUser.user, @post)
    respond_with(@settings)
  end

  private

  def respond_after_upload
    if @upload.media_asset.expunged?
      return render(json: { success: false, reason: "invalid", message: "That image #{@upload.media_asset.status_message}" }, status: :precondition_failed)
    end

    if @upload.errors.any?
      flash.now[:notice] = @upload.errors.full_messages.join("; ")
      return render(json: { success: false, reason: "invalid", message: @upload.errors.full_messages.join("; ") }, status: :precondition_failed)
    end

    respond_to do |format|
      format.json do
        return render(json: { success: false, reason: "duplicate", location: post_path(@upload.duplicate_post_id), post_id: @upload.duplicate_post_id }, status: :precondition_failed) if @upload.duplicate?
        return render(json: { success: false, reason: "invalid", message: @upload.pretty_status }, status: :precondition_failed) if @upload.failed?

        render(json: { success: true, location: post_path(@upload.post_id), post_id: @upload.post_id })
      end
    end
  end

  def ensure_uploads_enabled
    access_denied if Security::Lockdown.uploads_disabled? || CurrentUser.user.level < Security::Lockdown.uploads_min_level
  end
end
