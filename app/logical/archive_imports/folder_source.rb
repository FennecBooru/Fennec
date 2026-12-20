# frozen_string_literal: true

module ArchiveImports
  # the files in a folder inside the import folder
  module FolderSource
    EXTENSIONS = %w[jpg jpeg png gif webp webm mp4].freeze

    module_function

    def root
      Pathname.new(Fennec.config.archive_import_path).expand_path
    end

    # imported files are moved here when move_done is on, so they aren't scanned again
    def done_folder
      root.join("done")
    end

    def folder(import)
      root.join(import.path.to_s.delete_prefix("/")).expand_path
    end

    def validate(import)
      root = self.root.realpath
      real = folder(import).realpath
      if real != root && !real.to_s.start_with?("#{root}/")
        import.errors.add(:path, "has to be inside #{root}")
      elsif !real.directory?
        import.errors.add(:path, "is not a folder")
      elsif real == done_folder || real.to_s.start_with?("#{done_folder}/")
        import.errors.add(:path, "can't be the done folder")
      end
    rescue Errno::ENOENT
      import.errors.add(:path, "does not exist")
    end

    # files already found are skipped, so this picks up where it left off
    def scan(import)
      folder = folder(import)
      done = "#{done_folder}/"
      rows = Dir.glob("**/*", base: folder.to_s).sort.filter_map do |relative|
        file = folder.join(relative)
        next if file.to_s.start_with?(done) || !file.file? || EXTENSIONS.exclude?(file.extname.delete_prefix(".").downcase)
        { archive_import_id: import.id, path: file.relative_path_from(root).to_s }
      end
      ArchiveImportItem.insert_all(rows, unique_by: %i[archive_import_id path]) if rows.any?
    end

    def import(item)
      file = root.join(item.path)
      metadata = Metadata.for(file, item.archive_import)
      File.open(file, "rb") { |io| item.import_file(io, metadata, md5: Digest::MD5.file(file).hexdigest) }
    end

    # with the files next to it that its metadata came from
    def move_to_done(item, metadata)
      [root.join(item.path), *metadata.files].each do |source|
        next unless source.exist?
        target = done_folder.join(source.relative_path_from(root))
        FileUtils.mkdir_p(target.dirname)
        FileUtils.mv(source, target)
      end
    end
  end
end
