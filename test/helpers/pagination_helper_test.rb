# frozen_string_literal: true

require("test_helper")

class PaginationHelperTest < ActionView::TestCase
  should("drop api credentials from page links") do
    controller.params = ActionController::Parameters.new(tags: "fox", login: "someone", api_key: "secret")
    query = nav_params_for(2)[:params]

    assert_equal("fox", query[:tags])
    assert_equal(2, query[:page])
    assert_nil(query[:login])
    assert_nil(query[:api_key])
  end
end
