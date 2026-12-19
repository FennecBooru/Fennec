#!/bin/sh
# For docker/archive/compose.yaml: makes the secrets and database the first time, migrates after that, and compiles the assets
set -e
cd /app

if [ ! -f config.d/archive.rb ]; then
  echo "Making secrets"
  cat > config.d/archive.rb <<RUBY
# frozen_string_literal: true

# made by docker/archive/setup.sh
ENV["SECRET_TOKEN"] ||= "$(head -c 32 /dev/urandom | xxd -p -c 64)"
ENV["SESSION_SECRET_KEY"] ||= "$(head -c 32 /dev/urandom | xxd -p -c 64)"
ENV["RAILS_MASTER_KEY"] ||= "$(head -c 16 /dev/urandom | xxd -p -c 64)"

module Fennec
  class Config < YiffSpace::Config::Builder
    config(:remember_key) { "$(head -c 32 /dev/urandom | xxd -p -c 64)" }
  end
end
RUBY
fi

bundle exec rails db:create
if bundle exec rails runner 'exit(ActiveRecord::Base.connection.table_exists?(:schema_migrations))'; then
  echo "Migrating"
  bundle exec rails fixes:migrate_all
else
  echo "Loading schema"
  # this has every fixer as already run, the defaults they make are seeded instead
  bundle exec rails db:schema:load
  bundle exec rails db:migrate
  SEED_POST_COUNT=0 bundle exec rails db:seed
fi

if ! bundle exec rails runner 'exit(User.exists?(level: User::Levels::OWNER))'; then
  bin/fennec users:create "${ARCHIVE_OWNER:-archive}" --level owner --backdate
fi

echo "Compiling assets"
bundle exec rails assets:precompile
