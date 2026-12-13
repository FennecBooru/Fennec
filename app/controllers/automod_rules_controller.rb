# frozen_string_literal: true

class AutomodRulesController < ApplicationController
  requires_feature(:automod)
  before_action(:load_rule, only: %i[edit update destroy])
  respond_to(:html, :json)

  def index
    @rules = authorize(AutomodRule).html_includes(request, :creator)
                                   .search_current(search_params(AutomodRule))
                                   .paginate(params[:page], limit: params[:limit])
    respond_with(@rules)
  end

  def new
    @rule = authorize(AutomodRule.new_with_current(:creator, targets: %w[comments]))
  end

  def edit
    authorize(@rule)
  end

  def create
    @rule = authorize(AutomodRule.new_with_current(:creator, permitted_attributes(AutomodRule)))
    @rule.save
    respond_with(@rule, location: automod_rules_path)
  end

  def update
    authorize(@rule)
    @rule.update_with_current(:updater, permitted_attributes(@rule))
    respond_with(@rule, location: automod_rules_path)
  end

  def destroy
    authorize(@rule)
    @rule.destroy_with_current(:destroyer)
    respond_with(@rule, location: automod_rules_path)
  end

  private

  def load_rule
    @rule = AutomodRule.find(params[:id])
  end
end
