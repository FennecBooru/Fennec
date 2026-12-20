# frozen_string_literal: true

class AutomodRulesController < ApplicationController
  requires_feature(:automod)
  before_action(:load_rule, only: %i[edit update destroy])
  respond_to(:html, :json)

  openapi("Search AutoMod Rules", "You must be Admin+.", login: true, tag: "AutoMod Rules") do
    search(AutomodRule)
    returns([AutomodRule])
    errors(403)
  end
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

  openapi("Create AutoMod Rule", "You must be Admin+.", tag: "AutoMod Rules") do
    body(AutomodRule, required: %i[name regex])
    returns(AutomodRule, status: 201)
    errors(403, 422)
  end
  def create
    @rule = authorize(AutomodRule.new_with_current(:creator, permitted_attributes(AutomodRule)))
    @rule.save
    respond_with(@rule, location: automod_rules_path)
  end

  openapi("Edit AutoMod Rule", "You must be Admin+.", tag: "AutoMod Rules") do
    body(AutomodRule)
    returns(204)
    errors(403, 404, 422)
  end
  def update
    authorize(@rule)
    @rule.update_with_current(:updater, permitted_attributes(@rule))
    respond_with(@rule, location: automod_rules_path)
  end

  openapi("Delete AutoMod Rule", "You must be Admin+.", tag: "AutoMod Rules") do
    returns(204)
    errors(403, 404)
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
