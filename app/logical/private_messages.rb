# frozen_string_literal: true

# What messages between users are called on the site, which is set in the admin config
module PrivateMessages
  DEFAULT_NAME = "DMail"
  DEFAULT_PLURAL_NAME = "DMails"

  module_function

  def singular
    AdminConfig.instance.private_message_name.presence || DEFAULT_NAME
  end

  def plural
    AdminConfig.instance.private_message_plural_name.presence || DEFAULT_PLURAL_NAME
  end
end
