# frozen_string_literal: true

# only runs when a web server boots
Rails.application.server do
  message = CLI::Users.owner_hint
  next if message.nil?
  warn(message)
  Rails.logger.warn(message)
rescue ActiveRecord::ActiveRecordError
  # the database isn't set up yet
  nil
end
