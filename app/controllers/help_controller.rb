# frozen_string_literal: true

class HelpController < ApplicationController
  respond_to(:html, :json)
  helper(WikiPagesHelper)

  openapi("List Help Pages") do
    returns([HelpPage])
  end
  def index
    @help_pages = authorize(HelpPage).help_index
    respond_with(@help_pages)
  end

  openapi("Get Help Page") do
    path(:id, %i[integer string], "The ID or name of the help page.")
    returns(HelpPage)
    errors(404)
  end
  def show
    if params[:id] =~ /\A\d+\Z/
      @help = HelpPage.find(params[:id])
    else
      @help = HelpPage.find_by(name: params[:id])
    end
    authorize(@help, policy_class: HelpPagePolicy)
    if @help.blank?
      respond_to do |format|
        format.html { redirect_to(help_pages_path, notice: "The help page \"#{params[:id]}\" was not found") }
        format.json { raise(ActiveRecord::RecordNotFound) }
      end
      return
    end
    if @help.wiki_page.parent.present?
      @wiki_redirect = WikiPage.find_by(title: @help.wiki_page.parent_name)
    end
    respond_with(@help)
  end

  def new
    @help = authorize(HelpPage.new_with_current(:creator, permitted_attributes(HelpPage)))
    respond_with(@help)
  end

  def edit
    @help = authorize(HelpPage.find(params[:id]))
    respond_with(@help)
  end

  openapi("Create Help Page", "You must be Admin+.") do
    body(HelpPage, required: %i[name]) do
      field(:wiki_page_title, :string, "Can be used instead of wiki_page_id.")
      field(:related, :string, "The names of related help pages, separated by commas.")
    end
    returns(HelpPage, status: 201)
    errors(403, 422)
  end
  def create
    @help = authorize(HelpPage.new_with_current(:creator, permitted_attributes(HelpPage)))
    @help.save
    notice(@help.valid? ? "Help page created" : @help.errors.full_messages.join("; "))
    respond_with(@help)
  end

  openapi("Edit Help Page", "You must be Admin+.") do
    body(HelpPage) do
      field(:wiki_page_title, :string, "Can be used instead of wiki_page_id.")
      field(:related, :string, "The names of related help pages, separated by commas.")
    end
    returns(204)
    errors(403, 404, 422)
  end
  def update
    @help = authorize(HelpPage.find(params[:id]))
    @help.update_with_current(:updater, permitted_attributes(@help))
    notice(@help.errors.any? ? @help.errors.full_messages.join("; ") : "Help page updated")
    respond_with(@help)
  end

  openapi("Delete Help Page", "You must be Admin+.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    @help = authorize(HelpPage.find(params[:id]))
    @help.destroy_with_current(:destroyer)
    respond_with(@help)
  end
end
