# frozen_string_literal: true

class ArchiveImportSubscriptionsController < ApplicationController
  respond_to(:html, :json)
  before_action(:load_subscription, only: %i[edit update destroy check])

  openapi("Search Archive Import Subscriptions", "You must be Owner.") do
    search(ArchiveImportSubscription)
    returns([ArchiveImportSubscription])
    errors(403)
  end
  def index
    @subscriptions = authorize(ArchiveImportSubscription).search_current(search_params(ArchiveImportSubscription)).paginate(params[:page], limit: params[:limit])
    respond_with(@subscriptions)
  end

  def new
    @subscription = authorize(ArchiveImportSubscription.new)
  end

  def edit
    authorize(@subscription)
  end

  openapi("Create Archive Import Subscription", "You must be Owner.") do
    body(ArchiveImportSubscription, required: %i[query])
    returns(ArchiveImportSubscription, status: 201)
    errors(403, 422)
  end
  def create
    @subscription = authorize(ArchiveImportSubscription.new_with_current(:creator, permitted_attributes(ArchiveImportSubscription)))
    @subscription.save
    respond_with(@subscription, location: archive_import_subscriptions_path)
  end

  openapi("Edit Archive Import Subscription", "You must be Owner.") do
    body(ArchiveImportSubscription)
    returns(204)
    errors(403, 404, 422)
  end
  def update
    authorize(@subscription)
    @subscription.update(permitted_attributes(@subscription))
    respond_with(@subscription, location: archive_import_subscriptions_path)
  end

  openapi("Delete Archive Import Subscription", "You must be Owner.") do
    returns(204)
    errors(403, 404)
  end
  def destroy
    authorize(@subscription)
    @subscription.destroy
    respond_with(@subscription, location: archive_import_subscriptions_path)
  end

  openapi("Check Archive Import Subscription", "You must be Owner. Queues an import of the new posts now.") do
    returns(ArchiveImportSubscription, status: 201)
    errors(403, 404)
  end
  def check
    authorize(@subscription)
    @subscription.check!
    notice("Import queued")
    respond_with(@subscription, location: archive_import_subscriptions_path)
  end

  private

  def load_subscription
    @subscription = ArchiveImportSubscription.find(params[:id])
  end
end
