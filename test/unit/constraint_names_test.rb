# frozen_string_literal: true

require("test_helper")

# Postgres keeps the old names of constraints when a table or column is renamed, see rename_constraint in lib/migrations/helpers.rb
class ConstraintNamesTest < ActiveSupport::TestCase
  setup { @connection = ActiveRecord::Base.connection }

  # [table, column, name] of each constraint of a type, for every table including the ones of plugins
  def constraints(type)
    @connection.select_rows(<<~SQL.squish)
      SELECT pg_class.relname, pg_attribute.attname, pg_constraint.conname
      FROM pg_constraint
      JOIN pg_class ON pg_class.oid = pg_constraint.conrelid
      JOIN pg_attribute ON pg_attribute.attrelid = pg_class.oid AND pg_attribute.attnum = pg_constraint.conkey[1]
      WHERE pg_constraint.contype = '#{type}' AND pg_class.relnamespace = 'public'::regnamespace
      ORDER BY pg_class.relname, pg_attribute.attname
    SQL
  end

  def assert_names(type)
    list = constraints(type)

    assert_not_empty(list)
    wrong = list.filter_map do |table, column, name|
      expected = yield(table, column)
      "#{table}.#{column} is #{name}, should be #{expected}" if name != expected
    end

    assert_empty(wrong, wrong.join("\n"))
  end

  should("match for foreign keys") do
    assert_names("f") { |table, column| @connection.send(:foreign_key_name, table, column: column) }
  end

  should("match for primary keys") do
    assert_names("p") { |table, _column| "#{table}_pkey" }
  end

  should("match for not null") do
    assert_names("n") { |table, column| "#{table}_#{column}_not_null" }
  end
end
