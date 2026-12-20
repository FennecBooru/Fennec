# frozen_string_literal: true

module Tags
  class AliasesController < ApplicationController
    requires_feature(:tag_change_requests, only: %i[new create])
    respond_to(:html, :json)
    wrap_parameters(:tag_alias)
    before_action(:ensure_lockdown_disabled)

    openapi("Search Tag Aliases") do
      search(TagAlias)
      returns([TagAlias])
    end
    def index
      @tag_aliases = authorize(TagAlias).html_includes(request, :antecedent_tag, :consequent_tag, :creator, :approver)
                                        .search_current(search_params(TagAlias))
                                        .paginate(params[:page], limit: params[:limit])
      respond_with(@tag_aliases)
    end

    openapi("Get Tag Alias") do
      returns(TagAlias)
      errors(404)
    end
    def show
      @tag_alias = authorize(TagAlias.find(params[:id]))
      respond_with(@tag_alias)
    end

    def new
      @tag_alias = authorize(TagAlias.new_with_current(:creator))
    end

    def edit
      @tag_alias = authorize(TagAlias.find(params[:id]))
    end

    openapi("Create Tag Alias") do
      body(TagAlias, required: %i[antecedent_name consequent_name reason]) { field(:skip_forum, :boolean, "Don't create a forum topic.") }
      returns(TagAlias, status: 201)
      errors(403, 422)
    end
    def create
      @tag_alias_request = authorize(TagAliasRequest.new(**permitted_attributes(TagAlias).to_h.symbolize_keys, user: CurrentUser.user), policy_class: TagAliasPolicy)
      with_idempotency_token(TagAlias) { @tag_alias_request.create.tag_relationship&.persisted? }

      if @tag_alias_request.invalid?
        respond_with(@tag_alias_request) do |format|
          format.html { redirect_back_or_to(new_tag_alias_path, notice: @tag_alias_request.errors.full_messages.join("; ")) }
        end
      elsif @tag_alias_request.tag_relationship.forum_post
        respond_with(@tag_alias_request.tag_relationship, location: forum_topic_path(@tag_alias_request.forum_topic, page: @tag_alias_request.tag_relationship.forum_post.forum_topic_page, anchor: "forum_post_#{@tag_alias_request.tag_relationship.forum_post_id}"))
      else
        respond_with(@tag_alias_request.tag_relationship)
      end
    end

    openapi("Edit Tag Alias", "You must be the creator, or be able to manage tag change requests. Only pending ones can be changed.") do
      body(TagAlias)
      returns(204)
      errors(403, 404, 422)
    end
    def update
      @tag_alias = authorize(TagAlias.find(params[:id]))

      if @tag_alias.is_pending? && @tag_alias.editable_by?(CurrentUser.user)
        @tag_alias.update_with_current(:updater, permitted_attributes(@tag_alias))
      end

      respond_with(@tag_alias)
    end

    openapi("Reject Tag Alias", "You must be the creator, or be able to manage tag change requests.") do
      returns(204)
      errors(403, 404)
    end
    def destroy
      @tag_alias = authorize(TagAlias.find(params[:id]))
      @tag_alias.reject!(CurrentUser.user)
      respond_with(@tag_alias, location: tag_aliases_path)
    end

    openapi("Approve Tag Alias", "You must be able to manage tag change requests.") do
      returns(204)
      errors(403, 404)
    end
    def approve
      @tag_alias = authorize(TagAlias.find(params[:id]))
      @tag_alias.approve!(CurrentUser.user)
      respond_with(@tag_alias, location: tag_alias_path(@tag_alias))
    end

    def ensure_lockdown_disabled
      access_denied if Security::Lockdown.aiburs_disabled? && !CurrentUser.user.is_staff?
    end
  end
end
