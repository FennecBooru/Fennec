# frozen_string_literal: true

class ArchiveImportPolicy < ApplicationPolicy
  def index?
    user.is_owner?
  end

  def create?
    user.is_owner?
  end

  def retry?
    user.is_owner?
  end

  def permitted_attributes
    [:kind, :path, :query, :move_done, :import_pools, :merge_tags, { options: ArchiveImports.option_names }]
  end

  def permitted_search_params
    super + %i[kind status path query creator_id creator_name] + nested_search_params(creator: User)
  end

  def api_attributes
    super + %i[counts]
  end
end
