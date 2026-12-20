# frozen_string_literal: true

require("test_helper")

class TicketTypeTest < ActiveSupport::TestCase
  should("have partials for every type") do
    TicketType.names.each do |name|
      %w[types new_types].each do |folder|
        assert(ApplicationController.new.lookup_context.exists?("tickets/#{folder}/#{name.underscore}", [], true), "#{folder}/#{name}")
      end
    end
  end

  should("give a target name for every type") do
    user = create(:user)
    %i[artist character comment forum_post pool post post_set tag wiki_page].each do |type|
      model = create(type).class.last

      assert_predicate(Ticket.new(model: model, creator: user).bot_target_name, :present?, type)
    end
    private_message = create(:private_message, from: user, to: create(:user))

    assert_equal(user.name, Ticket.new(model: user).bot_target_name)
    assert_equal(user.name, Ticket.new(model: private_message).bot_target_name)
  end

  context("Defining a ticket type") do
    setup do
      @definitions = TicketType.definitions
      @user = create(:user)
      @mascot = create(:mascot)
    end

    teardown do
      TicketType.definitions = @definitions
    end

    should("allow reporting the model") do
      assert_not(build(:ticket, model: @mascot, creator: @user).valid?)
      TicketType.define("Mascot", view: TicketType::JANITOR, accused: -> { model.creator_id })
      ticket = create(:ticket, model: @mascot, creator: @user)

      assert_equal(@mascot.creator_id, ticket.accused_id)
      assert(ticket.can_view?(@user))
      assert(ticket.can_view?(create(:janitor_user)))
      assert_not(ticket.can_view?(create(:user)))
    end

    should("not replace existing types") do
      assert_raises(ArgumentError) { TicketType.define("Post") }
    end
  end
end
