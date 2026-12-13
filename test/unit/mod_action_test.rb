# frozen_string_literal: true

require("test_helper")

class ModActionTest < ActiveSupport::TestCase
  context("Registering a mod action") do
    setup do
      @admin = create(:admin_user)
      @formatters = ModAction.formatters
      ModAction.register(:test_thing_create, text: ->(mod, user) { "Created thing #{mod.test_thing} for #{user}" }, json: %i[test_thing user_id], values: %i[test_thing user_id])
    end

    teardown do
      ModAction.formatters = @formatters
    end

    should("format the action") do
      action = ModAction.log!(@admin, :test_thing_create, nil, test_thing: "abc", user_id: @admin.id)

      assert_equal("Created thing abc for \"#{@admin.name}\":/users/#{@admin.id}", action.reload.format_text)
      assert_equal({ test_thing: "abc", user_id: @admin.id }, action.format_json)
      assert_includes(ModAction.known_actions, :test_thing_create)
    end

    should("not replace existing actions or methods") do
      assert_raises(ArgumentError) { ModAction.register(:test_thing_create, text: -> {}) }
      assert_raises(ArgumentError) { ModAction.register(:ban_create, text: -> {}) }
      assert_raises(ArgumentError) { ModAction.register(:test_other, text: -> {}, values: %i[format_text]) }
      assert_not_includes(ModAction.known_actions, :test_other)
    end
  end
end
