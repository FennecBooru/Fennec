# frozen_string_literal: true

module TestHelpers
  module AssertMethods
    extend(ActiveSupport::Concern)

    def assert_error_response(key, *messages)
      assert_not_nil(@response.parsed_body.dig("errors", key))
      assert_same_elements(messages, @response.parsed_body.dig("errors", key))
    end

    # a param the search ignores still finds the only record a test made, so this checks that it's used at all
    def assert_search_changes_query(model, param, value, user)
      return unless model.respond_to?(:search) && model < ApplicationRecord
      value = value.to_s unless value.is_a?(Array) || value.is_a?(Hash) # like in a request
      with = CurrentUser.scoped(user) { model.search({ param => value }.with_indifferent_access, user).to_sql } # rubocop:disable YiffSpace/CurrentOutsideOfRequests
      without = CurrentUser.scoped(user) { model.search({}.with_indifferent_access, user).to_sql } # rubocop:disable YiffSpace/CurrentOutsideOfRequests

      assert_not_equal(without, with, "search[#{param}] doesn't change the query of #{model.name}")
    end
  end
end
