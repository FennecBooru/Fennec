# frozen_string_literal: true

class ArchiveImportSubscriptionsController < ApplicationController
  respond_to(:html, :json)
  before_action(:load_subscription, only: %i[edit update destroy check])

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

  def create
    @subscription = authorize(ArchiveImportSubscription.new_with_current(:creator, permitted_attributes(ArchiveImportSubscription)))
    @subscription.save
    respond_with(@subscription, location: archive_import_subscriptions_path)
  end

  def update
    authorize(@subscription)
    @subscription.update(permitted_attributes(@subscription))
    respond_with(@subscription, location: archive_import_subscriptions_path)
  end

  def destroy
    authorize(@subscription)
    @subscription.destroy
    respond_with(@subscription, location: archive_import_subscriptions_path)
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
