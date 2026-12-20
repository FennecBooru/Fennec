# frozen_string_literal: true

require("test_helper")

class ArchiveImportsControllerTest < ActionDispatch::IntegrationTest
  include(ActiveJob::TestHelper)

  context("The archive imports controller") do
    setup do
      @root = Pathname.new(Dir.mktmpdir)
      FileUtils.mkdir_p(@root.join("folder"))
      stub_env_config(:archive_import_path, @root.to_s)
      @owner = create(:owner_user)
      @import = create(:archive_import, creator: @owner, creator_ip_addr: "127.0.0.1")
      @import.items.create!(path: "a.jpg", status: "failed", status_message: "broken")
    end

    teardown do
      FileUtils.rm_rf(@root)
    end

    should("only be for the owner") do
      admin = create(:admin_user)
      get_auth(archive_imports_path, admin)

      assert_response(:forbidden)
      get_auth(archive_import_path(@import), admin)

      assert_response(:forbidden)
      post_auth(archive_imports_path, admin, params: { archive_import: { path: "folder" } })

      assert_response(:forbidden)
    end

    should("list imports") do
      get_auth(archive_imports_path, @owner)

      assert_response(:success)
      get_auth(archive_import_path(@import), @owner, params: { search: { status: "failed" } })

      assert_response(:success)
      assert_select("td", text: "broken")
      get_auth(new_archive_import_path, @owner)

      assert_response(:success)
    end

    should("create and queue an import") do
      assert_enqueued_with(job: ArchiveImportJob) do
        post_auth(archive_imports_path, @owner, params: { archive_import: { path: "folder", move_done: "1" } })
      end
      import = ArchiveImport.last

      assert_redirected_to(archive_import_path(import))
      assert_equal("folder", import.path)
      assert_predicate(import, :move_done?)
    end

    should("create an e621 import") do
      post_auth(archive_imports_path, @owner, params: { archive_import: { kind: "e621", query: "pool:5", import_pools: "1" } })
      import = ArchiveImport.last

      assert_redirected_to(archive_import_path(import))
      assert_equal("e621", import.kind)
      assert_equal("pool:5", import.query)
      assert_predicate(import, :import_pools?)
    end

    should("show sources from other plugins, and keep their options") do
      sources = ArchiveImports.sources.dup
      ArchiveImports.define_source(:stash, label: "Stash", options: %i[album], scan: ->(_) {}, import: ->(_) {})
      get_auth(new_archive_import_path, @owner)

      assert_select("select#archive_import_kind option[value=stash]", text: "Stash")
      post_auth(archive_imports_path, @owner, params: { archive_import: { kind: "stash", options: { album: "cats" } } })

      assert_equal({ "album" => "cats" }, ArchiveImport.last.options)
    ensure
      ArchiveImports.sources = sources
    end

    should("not create an import of a folder outside the import folder") do
      assert_no_difference("ArchiveImport.count") do
        post_auth(archive_imports_path, @owner, params: { archive_import: { path: "../" } })
      end
    end

    should("retry failed files") do
      assert_enqueued_with(job: ArchiveImportJob, args: [@import.id]) do
        post_auth(retry_archive_import_path(@import), @owner)
      end

      assert_predicate(@import.items.sole, :pending?)
    end
  end
end
