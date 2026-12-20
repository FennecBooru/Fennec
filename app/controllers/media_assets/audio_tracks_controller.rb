# frozen_string_literal: true

module MediaAssets
  class AudioTracksController < BaseController
    requires_feature(:audio_tracks)

    openapi("Finish Audio Track Upload", "After every chunk has been sent.") do
      returns(:object) do
        field(:success, :boolean, enum: [true])
        field(:location, :string)
        field(:post_id, :integer)
        field(:audio_track_id, :integer)
      end
      errors(403, 404, 422 => :MessageError)
    end
    def finalize
      @asset = authorize(asset_class.find(params[:id]))
      @asset.finalize!
      @asset.reload_audio_track
      return respond_with(@asset) if @asset.errors.any?
      return render_expected_error(422, @asset.pretty_status) if @asset.failed?
      return respond_with(@asset) if @asset.audio_track.blank?
      render(json: { success: true, location: post_path(@asset.audio_track.post_id), post_id: @asset.audio_track.post_id, audio_track_id: @asset.audio_track.id })
    end

    protected

    def asset_class
      AudioTrackMediaAsset
    end
  end
end
