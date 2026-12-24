# frozen_string_literal: true

module Posts
  class VersionsController < ApplicationController
    respond_to(:html, :json)
    respond_to(:js, only: %i[undo])

    openapi("Search Post Versions", "Only the most recent 10,000 can be paged through with page numbers.") do
      search(PostVersion) do
        field(:updater_name, :string)
        field(:updater_id, :integer)
        field(:post_id, :integer)
        field(:start_id, :integer)
        field(:rating, :string, enum: %w[s q e])
        field(:rating_changed, :string, enum: %w[s q e any])
        field(:parent_id, :integer)
        field(:parent_id_changed, :boolean)
        field(:tags, :string)
        field(:tags_added, :string)
        field(:tags_removed, :string)
        field(:locked_tags, :string)
        field(:locked_tags_added, :string)
        field(:locked_tags_removed, :string)
        field(:reason, :string)
        field(:description, :string)
        field(:description_changed, :boolean)
        field(:source_changed, :boolean)
        field(:uploads, :string, enum: %w[included excluded only])
      end
      returns([PostVersion])
    end
    def index
      @post_versions = authorize(PostVersion).search_current(search_params)
                                             .paginate(params[:page], limit: params[:limit], max_count: 10_000, includes: [:updater, { post: [:versions] }])
      respond_with(@post_versions)
    end

    openapi("Undo Post Version") do
      returns(204)
      errors(400, 403, 404)
    end
    def undo
      @post_version = authorize(PostVersion.find(params[:id]))
      can_edit = CurrentUser.can_post_edit_with_reason
      raise(User::PrivilegeError, "Updater #{User.throttle_reason(can_edit)}") unless can_edit == true

      @post_version.undo!(CurrentUser.user)
    end
  end
end
