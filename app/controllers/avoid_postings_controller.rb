# frozen_string_literal: true

class AvoidPostingsController < ApplicationController
  respond_to(:html, :json)
  requires_feature(:avoid_posting)
  before_action(:load_avoid_posting, except: %i[index new create])
  helper_method(:search_params)

  def index
    @avoid_postings = authorize(AvoidPosting).html_includes(request, :tag, :creator, :artist)
                                             .search_current(search_params(AvoidPosting))
                                             .paginate(params[:page], limit: params[:limit])
    respond_with(@avoid_postings)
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

  def create
    @avoid_posting = authorize(AvoidPosting.new_with_current(:creator, ordered_attributes))
    @avoid_posting.save
    flash[:notice] = @avoid_posting.artist_notices.join("\n") if @avoid_posting.persisted? && @avoid_posting.artist_notices.any?
    respond_with(@avoid_posting)
  end

  def update
    authorize(@avoid_posting).update_with_current(:updater, ordered_attributes)
    notice(@avoid_posting.valid? ? "Avoid posting entry updated" : @avoid_posting.errors.full_messages.join("; "))
    respond_with(@avoid_posting)
  end

  def destroy
    authorize(@avoid_posting).destroy_with_current(:destroyer)
    notice("Avoid posting entry destroyed")
    respond_with(@avoid_posting) do |format|
      format.html { redirect_to(avoid_postings_path) }
    end
  end

  def delete
    authorize(@avoid_posting).soft_delete_with_current(:updater)
    notice("Avoid posting entry deleted")
    respond_with(@avoid_posting) do |format|
      format.html { redirect_back_or_to(avoid_posting_path(@avoid_posting)) }
    end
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
