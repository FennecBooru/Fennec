# frozen_string_literal: true

module ArchiveImports
  # the sources, readers, and hooks that come with the site, which use the same methods plugins do
  module BuiltIn
    module_function

    def register!
      ArchiveImports.define_source(:e621, label: "e621", form: "archive_imports/sources/e621", validate: E621Source.method(:validate), scan: E621Source.method(:scan),
                                          import: E621Source.method(:import), describe: ->(import) { "e621: #{import.query}" },
                                          item_url: ->(item) { "https://e621.net/posts/#{item.e621_id}" if item.e621_id })
      ArchiveImports.define_source(:folder, label: "Folder", form: "archive_imports/sources/folder", validate: FolderSource.method(:validate), scan: FolderSource.method(:scan),
                                            import: FolderSource.method(:import), describe: ->(import) { "Folder: #{import.path.presence || '/'}" })

      ArchiveImports.add_reader(:e621) { |path, import| Metadata.from_e621_json(path, import) }
      ArchiveImports.add_reader(:text) { |path, _import| Metadata.from_text(path) }
      ArchiveImports.add_reader(:tags_json) { |path, _import| Metadata.from_tags_json(path) }

      ArchiveImports.after_item(:move_done) do |item, _post, metadata|
        FolderSource.move_to_done(item, metadata) if item.archive_import.kind == "folder" && item.archive_import.move_done?
      end
      ArchiveImports.after_import(:pools) { |import| E621Source.sync_pools(import) }
    end
  end
end
