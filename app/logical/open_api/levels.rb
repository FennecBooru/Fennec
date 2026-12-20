# frozen_string_literal: true

module OpenApi
  # Finds what's only available to some users by asking the policies as someone of each level
  module Levels
    module_function

    LEVELS = [User::Levels::ANONYMOUS, User::Levels::MEMBER, User::Levels::TRUSTED, User::Levels::JANITOR, User::Levels::MODERATOR, User::Levels::ADMIN, User::Levels::OWNER].freeze

    # the block returns names for a policy, the result has the lowest level that gets each of them
    def lowest(record)
      LEVELS.each_with_object({}) do |level, result|
        yield(Pundit.policy!(user(level), record)).each { |name| result[name] ||= level }
      end
    end

    def user(level)
      # the id is so it isn't seen as the owner of unsaved records
      User.new(id: -1, level: level)
    end

    # from: the lowest level that can do the thing it's a part of
    def describe(schema, level, from: User::Levels::ANONYMOUS)
      return schema unless level > from
      { **schema, description: [schema[:description], "#{User::Levels.id_to_name(level)}+ only."].compact.join(" ") }
    end
  end
end
