# frozen_string_literal: true

require("test_helper")

class ArchiveImportExtensionsTest < ActiveSupport::TestCase
  setup do
    @root = Pathname.new(Dir.mktmpdir)
    stub_env_config(:archive_import_path, @root.to_s)
    @user = create(:owner_user)
    @registered = { sources: ArchiveImports.sources.dup, readers: ArchiveImports.readers.dup, item_hooks: ArchiveImports.item_hooks.dup, import_hooks: ArchiveImports.import_hooks.dup }
  end

  teardown do
    @registered.each { |name, value| ArchiveImports.public_send(:"#{name}=", value) }
    FileUtils.rm_rf(@root)
  end

  def run_import(kind, **)
    ArchiveImport.create!(creator: @user, creator_ip_addr: "127.0.0.1", kind: kind, **).tap(&:process!)
  end

  context("Other plugins") do
    should("be able to add sources") do
      fixture = file_fixture("test.jpg")
      ArchiveImports.define_source(:stash, label: "Stash", options: %i[album],
                                           validate: ->(import) { import.errors.add(:base, "needs an album") if import.options["album"].blank? },
                                           scan:     ->(import) { import.items.create!(path: "#{import.options['album']}/1") },
                                           import:   ->(item) do
                                             metadata = ArchiveImports::Metadata.new(tag_string: "from_stash")
                                             File.open(fixture, "rb") { |io| item.import_file(io, metadata, md5: Digest::MD5.file(fixture).hexdigest) }
                                           end,
                                           item_url: ->(item) { "https://stash.example/#{item.path}" })

      assert_equal(["needs an album"], ArchiveImport.new(creator: @user, kind: "stash").tap(&:validate).errors.full_messages)
      assert_includes(ArchiveImports.option_names, "album")

      import = run_import("stash", options: { album: "cats" })

      assert_predicate(import, :completed?)
      assert_includes(import.items.sole.post.tag_array, "from_stash")
      assert_equal("https://stash.example/cats/1", import.items.sole.url)
      assert_equal("Stash", import.description)
      assert_equal(["Kind is not included in the list"], ArchiveImport.new(creator: @user, kind: "nowhere").tap(&:validate).errors.full_messages)
    end

    should("be able to read metadata before the others") do
      ArchiveImports.add_reader(:exif, before: "e621") { |path, _import| ArchiveImports::Metadata.new(tag_string: "read_by_plugin") if path.basename.to_s == "a.jpg" }
      FileUtils.cp(file_fixture("test.jpg"), @root.join("a.jpg"))
      File.write(@root.join("a.txt"), "from_text")
      FileUtils.cp(file_fixture("test.png"), @root.join("b.png"))
      File.write(@root.join("b.txt"), "from_text")
      import = run_import("folder")

      assert_includes(import.items.find_by(path: "a.jpg").post.tag_array, "read_by_plugin")
      assert_includes(import.items.find_by(path: "b.png").post.tag_array, "from_text")
    end

    should("be told about each item, and add messages after an import") do
      seen = []
      ArchiveImports.after_item(:test) { |item, post, _metadata| seen << [item.status, post.id] }
      ArchiveImports.after_import(:test) { |import| ["checked #{import.items.count}"] }
      FileUtils.cp(file_fixture("test.jpg"), @root.join("a.jpg"))
      import = run_import("folder")

      assert_equal([["imported", import.items.sole.post_id]], seen)
      assert_equal("checked 1", import.status_message)
    end
  end
end
