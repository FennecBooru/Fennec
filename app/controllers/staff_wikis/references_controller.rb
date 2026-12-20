# frozen_string_literal: true

module StaffWikis
  class ReferencesController < ApplicationController
    respond_to(:html, :json)
    before_action(:load_staff_wiki)

    openapi("Add Staff Wiki Page Reference", "You must be Janitor+. Links the page to a user, artist, or other page.") do
      body(StaffWikiRef, required: %i[related_type related_id])
      returns(StaffWikiRef, status: 201)
      errors(403, 404, 422)
    end
    def create
      @reference = authorize(@staff_wiki.references.new(permitted_attributes(StaffWikiRef)))
      @reference.save
      notice(@reference.errors.any? ? @reference.errors.full_messages.join("; ") : "Reference added")
      respond_with(@reference, location: staff_wiki_path(@staff_wiki))
    end

    openapi("Bulk Add Staff Wiki Page References", "You must be Janitor+.") do
      param(:urls, :string, "Links to users, artists, or staff wiki pages, separated by spaces or new lines.", required: true)
      returns(302, "Redirects to the page, even for JSON")
      errors(403, 404)
    end
    def bulk_create
      authorize(StaffWikiRef)
      result = StaffWikiRefParser.parse(params[:urls])
      created = result.references.count { |attributes| @staff_wiki.references.create(attributes).persisted? }
      skipped = result.references.size - created

      messages = ["Added #{created} #{'reference'.pluralize(created)}"]
      messages << "#{skipped} already existed" if skipped > 0
      messages << "#{result.failures.size} couldn't be found: #{result.failures.pluck(:input).join(', ')}" if result.failures.any?
      redirect_to(staff_wiki_path(@staff_wiki), notice: messages.join("; "))
    end

    openapi("Remove Staff Wiki Page Reference", "You must be Janitor+.") do
      returns(204)
      errors(403, 404)
    end
    def destroy
      @reference = authorize(@staff_wiki.references.find(params[:id]))
      @reference.destroy
      notice("Reference removed")
      respond_with(@reference, location: staff_wiki_path(@staff_wiki))
    end

    private

    def load_staff_wiki
      @staff_wiki = StaffWiki.find(params[:staff_wiki_id])
    end
  end
end
