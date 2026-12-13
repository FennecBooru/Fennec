# frozen_string_literal: true

require("test_helper")
require("action_view/testing/resolvers")

class ViewSlotsTest < ActionDispatch::IntegrationTest
  setup do
    @entries = ViewSlots.entries
    @user = create(:moderator_user)
    @post = create(:post)
    @pages = {
      head:                posts_path,
      main_links:          posts_path,
      home:                root_path,
      post_sidebar:        post_path(@post),
      post_options:        post_path(@post),
      post_history:        post_path(@post),
      post_controls:       post_path(@post),
      post_bottom:         post_path(@post),
      user_profile:        user_path(@user),
      moderator_dashboard: moderator_dashboard_path,
    }
  end

  teardown do
    ViewSlots.entries = @entries
  end

  should("render in every slot with its locals") do
    assert_same_elements(ViewSlots::SLOTS.keys, @pages.keys)
    ViewSlots::SLOTS.each_key { |slot| ViewSlots.add(slot, "test/#{slot}") }
    partials = ViewSlots::SLOTS.to_h { |slot, locals| ["test/_#{slot}.html.erb", "<b id=\"slot-#{slot}\">#{locals.map { |name| "<%= #{name}.id %>" }.join}</b>"] }
    resolver = ActionView::FixtureResolver.new(partials)
    # each controller has its own copy of the view paths
    controllers = [ApplicationController, *ApplicationController.descendants].index_with(&:view_paths)
    controllers.each_key { |controller| controller.prepend_view_path(resolver) }
    @pages.each do |slot, path|
      get_auth(path, @user)

      assert_response(:success, slot)
      assert_select("#slot-#{slot}", { count: 1, text: { post: @post, user: @user }[ViewSlots::SLOTS[slot].first]&.id.to_s }, slot)
    end
  ensure
    controllers&.each { |controller, paths| controller.view_paths = paths }
  end

  should("hide partials from users who can't see them") do
    ViewSlots.add(:main_links, "test/one", feature: :pools)
    ViewSlots.add(:main_links, "test/two", visible: ->(user) { user.is_admin? })

    assert_equal(%w[test/one], ViewSlots.partials_for(:main_links, @user))
    assert_equal(%w[test/one test/two], ViewSlots.partials_for(:main_links, create(:admin_user)))
    stub_admin_config(:enable_pools, false)

    assert_empty(ViewSlots.partials_for(:main_links, @user))
    assert_raises(ArgumentError) { ViewSlots.add(:nonexistent, "test/one") }
    assert_raises(ArgumentError) { ViewSlots.add(:home, "test/one", feature: :nonexistent) }
  end
end
