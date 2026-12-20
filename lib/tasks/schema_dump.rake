# frozen_string_literal: true

# the ruby schema cannot be depended on to actually load the schema due to it missing certain features like functions,
# but we still dump it for use with rubocop rules
Rake::Task["db:schema:dump"].enhance do
  Fennec::Plugin.remove_functions_from_dump(ActiveRecord::Tasks::DatabaseTasks.schema_dump_path(ActiveRecord::Base.connection_db_config))
  Fennec::Plugin.dump_all
  Rails.root.join("db/schema.rb").open("w") do |stream|
    ActiveRecord::SchemaDumper.dump(ActiveRecord::Base.connection_pool, stream)
  end
end
