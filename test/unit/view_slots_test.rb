# frozen_string_literal: true

require("test_helper")
require("action_view/testing/resolvers")

class ViewSlotsTest < ActionDispatch::IntegrationTest
  setup do
    @entries = ViewSlots.entries
    # archive imports are only for owners
    @user = create(:owner_user)
    @post = create(:post)
    @root = Dir.mktmpdir
    stub_env_config(:archive_import_path, @root)
    @import = create(:archive_import, creator: @user, creator_ip_addr: "127.0.0.1")
    @import.items.create!(path: "a.png")
    @pages = {
      head:                        posts_path,
      main_links:                  posts_path,
      home:                        root_path,
      post_sidebar:                post_path(@post),
      post_options:                post_path(@post),
      post_history:                post_path(@post),
      post_controls:               post_path(@post),
      post_bottom:                 post_path(@post),
      user_profile:                user_path(@user),
      moderator_dashboard:         moderator_dashboard_path,
      archive_import_form:         new_archive_import_path,
      archive_import_item_columns: archive_import_path(@import),
    }
  end

  teardown do
    ViewSlots.entries = @entries
    FileUtils.rm_rf(@root)
  end

  should("render in every slot with its locals") do
    assert_same_elements(ViewSlots.slots.keys, @pages.keys)
    ViewSlots.slots.each_key { |slot| ViewSlots.add(slot, "test/#{slot}") }
    # locals other than records only have to be there
    partials = ViewSlots.slots.to_h { |slot, locals| ["test/_#{slot}.html.erb", "<b id=\"slot-#{slot}\">#{locals.map { |name| %i[post user].include?(name) ? "<%= #{name}.id %>" : "<% #{name} %>" }.join}</b>"] }
    resolver = ActionView::FixtureResolver.new(partials)
    # each controller has its own copy of the view paths
    controllers = [ApplicationController, *ApplicationController.descendants].index_with(&:view_paths)
    controllers.each_key { |controller| controller.prepend_view_path(resolver) }
    @pages.each do |slot, path|
      get_auth(path, @user)

      assert_response(:success, slot)
      assert_select("#slot-#{slot}", { count: 1, text: { post: @post, user: @user }[ViewSlots.slots[slot].first]&.id.to_s }, slot)
    end
  ensure
    controllers&.each { |controller, paths| controller.view_paths = paths }
  end

  should("hide partials from users who can't see them") do
    ViewSlots.add(:main_links, "test/one", feature: :pools)
    ViewSlots.add(:main_links, "test/two", visible: ->(user) { user.is_admin? })

    moderator = create(:moderator_user)

    assert_equal(%w[test/one], ViewSlots.partials_for(:main_links, moderator))
    assert_equal(%w[test/one test/two], ViewSlots.partials_for(:main_links, create(:admin_user)))
    stub_admin_config(:enable_pools, false)

    assert_empty(ViewSlots.partials_for(:main_links, moderator))
    assert_raises(ArgumentError) { ViewSlots.add(:nonexistent, "test/one") }
    assert_raises(ArgumentError) { ViewSlots.add(:home, "test/one", feature: :nonexistent) }
  end
end
