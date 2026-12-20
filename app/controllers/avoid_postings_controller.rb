# frozen_string_literal: true

class AvoidPostingsController < ApplicationController
  respond_to(:html, :json)
  requires_feature(:avoid_posting)
  before_action(:load_avoid_posting, except: %i[index new create])
  helper_method(:search_params)

  openapi("Search Avoid Posting Entries") do
    search(AvoidPosting)
    returns([AvoidPosting])
  end
  def index
    @avoid_postings = authorize(AvoidPosting).html_includes(request, :tag, :creator, :artist)
                                             .search_current(search_params(AvoidPosting))
                                             .paginate(params[:page], limit: params[:limit])
    respond_with(@avoid_postings)
  end

  openapi("Get Avoid Posting Entry") do
    path(:id, %i[integer string], "The ID of the avoid posting entry, or the name of its tag.")
    returns(AvoidPosting)
    errors(404)
  end
  def show
    authorize(@avoid_posting)
    respond_with(@avoid_posting)
  end

  def new
    @avoid_posting = authorize(AvoidPosting.new_with_current(:creator, permitted_attributes(AvoidPosting).except(:artist_attributes)))
    @avoid_posting.category ||= AvoidPosting.categories.first&.name
    respond_with(@avoid_posting)
  end

  def edit
    authorize(@avoid_posting)
  end

  openapi("Create Avoid Posting Entry", "You must be Owner+. Either `tag_name` or the `name` in `artist_attributes` is required.") do
    body(AvoidPosting) do
      field(:tag_name, :string, "The tag to add, aliases are followed. Its category must be one of the avoid posting categories in the admin config.")
      field(:category, :string, "The category name to create the tag in, if it doesn't exist yet. Defaults to artist when the name in artist_attributes is used.")
      field(:artist_attributes, :object, "Only used for artist tags. An artist is created if one doesn't exist.") do
        field(:id, :integer, required: false)
        field(:name, :string, "The name of the artist, used as the tag name if tag_name isn't given.", required: false)
        field(:other_names, [:string], required: false)
        field(:other_names_string, :string, required: false)
        field(:linked_user_id, :integer, nullable: true, required: false)
      end
    end
    returns(AvoidPosting, status: 201)
    errors(403, 422)
  end
  def create
    @avoid_posting = authorize(AvoidPosting.new_with_current(:creator, ordered_attributes))
    @avoid_posting.save
    flash[:notice] = @avoid_posting.artist_notices.join("\n") if @avoid_posting.persisted? && @avoid_posting.artist_notices.any?
    respond_with(@avoid_posting)
  end

  openapi("Edit Avoid Posting Entry", "You must be Owner+.") do
    path(:id, %i[integer string], "The ID of the avoid posting entry, or the name of its tag.")
    body(AvoidPosting) do
      field(:artist_attributes, :object, "Only used for artist tags. An artist is created if one doesn't exist.") do
        field(:id, :integer, required: false)
        field(:name, :string, "Renames the artist, the entry moves to the new tag.", required: false)
        field(:other_names, [:string], required: false)
        field(:other_names_string, :string, required: false)
        field(:linked_user_id, :integer, nullable: true, required: false)
      end
    end
    returns(204)
    errors(403, 404, 422)
  end
  def update
    authorize(@avoid_posting).update_with_current(:updater, ordered_attributes)
    notice(@avoid_posting.valid? ? "Avoid posting entry updated" : @avoid_posting.errors.full_messages.join("; "))
    respond_with(@avoid_posting)
  end

  openapi("Destroy Avoid Posting Entry", "You must be Owner+.") do
    path(:id, %i[integer string], "The ID of the avoid posting entry, or the name of its tag.")
    returns(204)
    errors(403, 404)
  end
  def destroy
    authorize(@avoid_posting).destroy_with_current(:destroyer)
    notice("Avoid posting entry destroyed")
    respond_with(@avoid_posting) do |format|
      format.html { redirect_to(avoid_postings_path) }
    end
  end

  openapi("Delete Avoid Posting Entry", "You must be Owner+.") do
    path(:id, %i[integer string], "The ID of the avoid posting entry, or the name of its tag.")
    returns(204)
    errors(403, 404)
  end
  def delete
    authorize(@avoid_posting).soft_delete_with_current(:updater)
    notice("Avoid posting entry deleted")
    respond_with(@avoid_posting) do |format|
      format.html { redirect_back_or_to(avoid_posting_path(@avoid_posting)) }
    end
  end

  openapi("Undelete Avoid Posting Entry", "You must be Owner+.") do
    path(:id, %i[integer string], "The ID of the avoid posting entry, or the name of its tag.")
    returns(204)
    errors(403, 404)
  end
  def undelete
    authorize(@avoid_posting).soft_undelete_with_current(:updater)
    notice("Avoid posting entry undeleted")
    respond_with(@avoid_posting) do |format|
      format.html { redirect_back_or_to(avoid_posting_path(@avoid_posting)) }
    end
  end

  private

  # the category has to be set before the tag name, and the tag before the artist attributes
  def ordered_attributes
    attributes = permitted_attributes(@avoid_posting || AvoidPosting)
    attributes.slice(:category, :tag_name).merge(attributes.except(:category, :tag_name, :artist_attributes)).merge(attributes.slice(:artist_attributes))
  end

  def load_avoid_posting
    id = params[:id]
    if id =~ /\A\d+\z/
      @avoid_posting = AvoidPosting.find(id)
    else
      @avoid_posting = AvoidPosting.joins(:tag).find_by!("tags.name": id)
    end
  end
end
