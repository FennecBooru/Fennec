# frozen_string_literal: true

class DbExportsController < ApplicationController
  respond_to(:html, :json)
  requires_feature(:db_exports)

  openapi("List Database Exports", tag: "Database Exports") do
    returns([DbExport])
  end
  def index
    @exports = DbExport.where.not(name: Feature.disabled(:exports)).order(:name, :date)
    respond_with(@exports)
  end
end
