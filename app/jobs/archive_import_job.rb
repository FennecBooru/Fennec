# frozen_string_literal: true

class ArchiveImportJob < ApplicationJob
  queue_as(:low)

  def perform(import_id)
    ArchiveImport.find_by(id: import_id)&.process!
  end
end
