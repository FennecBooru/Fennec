# frozen_string_literal: true

# Where archive imports come from and what reads their metadata, which plugins can add to
module ArchiveImports
  Source = Struct.new(:name, :label, :form, :options, :describe, :item_url, :validate, :scan, :import, :after, :before, keyword_init: true)
  Reader = Struct.new(:name, :block, :after, :before, keyword_init: true)

  mattr_accessor(:sources, default: {})
  mattr_accessor(:readers, default: {})
  mattr_accessor(:extra_options, default: [])
  mattr_accessor(:item_hooks, default: {})
  mattr_accessor(:import_hooks, default: {})

  # A place to import from. scan adds an import's items, and import imports one with item.import_file or item.skip!, both
  # are given the import or item. form is a partial with its fields, given the form as f, and options are the names of the
  # fields it keeps in the import's options. describe and item_url are for lists, validate adds errors to an import
  def self.define_source(name, label:, scan:, import:, form: nil, options: [], describe: nil, item_url: nil, validate: nil, after: nil, before: nil)
    sources[name.to_s] = Source.new(name: name.to_s, label: label, form: form, options: options.map(&:to_s), describe: describe, item_url: item_url,
                                    validate: validate, scan: scan, import: import, after: after, before: before)
  end

  def self.source(name)
    sources.fetch(name.to_s)
  end

  def self.sorted_sources
    Positioning.sort(sources.values, &:name)
  end

  # Reads what's known about a file in a folder from the ones next to it. The block is given the file's path and the import,
  # and returns ArchiveImports::Metadata, or nil to leave it to the next one
  def self.add_reader(name, after: nil, before: nil, &block)
    readers[name.to_s] = Reader.new(name: name.to_s, block: block, after: after, before: before)
  end

  def self.sorted_readers
    Positioning.sort(readers.values, &:name)
  end

  # Fields added to the form by a source or with the archive_import_form slot, which are kept in the import's options
  def self.add_options(*names)
    self.extra_options = (extra_options + names.map(&:to_s)).uniq
  end

  def self.option_names
    (sources.values.flat_map(&:options) + extra_options).uniq
  end

  # Runs after each item that's imported or a duplicate, given the item, its post, and its metadata
  def self.after_item(name, &block)
    item_hooks[name.to_s] = block
  end

  # Runs after an import has gone through its items, given the import. It returns messages about anything that went wrong
  def self.after_import(name, &block)
    import_hooks[name.to_s] = block
  end
end
