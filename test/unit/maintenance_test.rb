# frozen_string_literal: true

require("test_helper")

class MaintenanceTest < ActiveSupport::TestCase
  context("daily maintenance") do
    should("work") do
      assert_nothing_raised { Maintenance.daily }
    end
  end

  context("registered tasks") do
    setup { @tasks = Maintenance.tasks }
    teardown { Maintenance.tasks = @tasks }

    should("run on their schedule, even when another one fails") do
      ran = []
      Maintenance.register(:hourly, "broken") { raise("broken") }
      Maintenance.register(:hourly, "working") { ran << :hourly }
      Maintenance.register(:daily, "working") { ran << :daily }
      Maintenance.hourly

      assert_equal(%i[hourly], ran)
      Maintenance.daily

      assert_equal(%i[hourly daily], ran)
      assert_raises(ArgumentError) { Maintenance.register(:daily, "working") { nil } }
      assert_raises(KeyError) { Maintenance.register(:weekly, "working") { nil } }
    end
  end

  context("hourly maintenance") do
    should("work") do
      assert_nothing_raised { Maintenance.hourly }
    end
  end
end
