# frozen_string_literal: true

require("test_helper")

# Reverts every migration (oldest last) and reapplies them all (oldest first), then confirms the
# resulting schema is byte-for-byte what db/structure.sql says it should be - i.e. nobody's `down`
# (hand-written or auto-inverted from `change`) has quietly drifted from what `up` actually produces.
#
# Runs against its own throwaway clone of the test template, so the database every other test uses
# is never touched. Transactional wrapping has to be off since pg_dump only sees committed DDL.
class MigrationsTest < ActiveSupport::TestCase
  self.use_transactional_tests = false

  should("revert and reapply every migration with no schema drift") do
    original_config = ActiveRecord::Base.connection_db_config
    name = "#{original_config.database}-migrations"
    config = ActiveRecord::DatabaseConfigurations::HashConfig.new(original_config.env_name, original_config.name, original_config.configuration_hash.merge(database: name))
    # config_override! (lib/migrations/config_override.rb) swaps these constants for bare classes
    # while a migration runs, so make sure they're put back for the tests that run next
    original_constants = %i[AdminConfig Config].filter_map { |const| [const, Object.const_get(const)] if Object.const_defined?(const) }

    IsolatedDatabase.clone!(name)
    begin
      ActiveRecord::Base.establish_connection(config)
      migration_context = ActiveRecord::Base.connection.pool.migration_context
      versions = migration_context.migrations.map(&:version).sort

      # `fixes` is a real table (see db/migrate/*_create_fixes.rb) - reverting every migration drops
      # it along with everything else, and a requires_fix-guarded migration (see
      # YiffSpace::Fixers::RequiresFix) checks its rows while reapplying. Capture what's already
      # recorded as applied and restore it the moment the table exists again during the replay, so
      # those checks see the same state a real database (which never lost this history) would.
      applied_fixes = YiffSpace::FixTracker.applied.to_a

      versions.reverse_each { |version| migration_context.run(:down, version) }
      versions.each do |version|
        migration_context.run(:up, version)
        next if applied_fixes.empty? || !ActiveRecord::Base.connection.table_exists?(:fixes)
        next if ActiveRecord::Base.connection.select_value("SELECT 1 FROM fixes LIMIT 1").present?

        values = applied_fixes.map { |id, index| "(#{id}, #{index.nil? ? 'NULL' : index})" }.join(", ")
        ActiveRecord::Base.connection.execute(%(INSERT INTO fixes (id, "index") VALUES #{values}))
        applied_fixes = []
      end

      Tempfile.create(["migrations_test_structure", ".sql"]) do |file|
        ActiveRecord::Tasks::DatabaseTasks.structure_dump(config, file.path)

        assert_equal(normalized_structure_sql(Rails.root.join("db/structure.sql")), normalized_structure_sql(file.path))
      end
    ensure
      ActiveRecord::Base.establish_connection(original_config)
      IsolatedDatabase.drop!(name)
      original_constants.each do |const, klass|
        Object.send(:remove_const, const) if Object.const_defined?(const, false)
        Object.const_set(const, klass)
      end
      # migrations can load models mid-way through, leaving them with an older table's columns
      ActiveRecord::Base.descendants.each(&:reset_column_information)
    end
  end

  private

  # Two things about db/structure.sql aren't reproduced by replaying migrations from scratch, and
  # neither is actually a schema difference:
  #
  # - `INSERT INTO` blocks: `pg_dump --schema-only` never includes table data, but `db:schema:dump`
  #   separately appends both schema_migrations' own rows and (see YiffSpace::FixTracker.dump_structure_sql!)
  #   fixes' rows. Both are bookkeeping data, not schema, and dropping a table via `down`
  #   legitimately can't bring back rows that were never inserted by a migration in the first
  #   place - the `applied_fixes` dance above re-seeds fixes' specifically because a
  #   requires_fix-guarded migration actually reads it back while reapplying, unlike
  #   schema_migrations which nothing here consults.
  # - Column order inside a table: a migration's timestamp doesn't always match the order it was
  #   really run in production (a rebased/squashed history), so reapplying today's files in filename
  #   order can add a column at a different physical position than history did. Postgres addresses
  #   columns by name everywhere, so this has no behavioral effect - sort each table's column list
  #   before comparing, so a pure reordering doesn't fail the test while every other difference still
  #   does.
  def normalized_structure_sql(path)
    sql = File.read(path)
    sql = sql.gsub(/^INSERT INTO .*?\);\n/m, "").gsub(/\n{3,}/, "\n\n")
    sql.gsub(/^CREATE TABLE ([\w.]+) \(\n(.*?)\n\);/m) do
      "CREATE TABLE #{Regexp.last_match(1)} (\n#{Regexp.last_match(2).split(",\n").sort.join(",\n")}\n);"
    end
  end
end
