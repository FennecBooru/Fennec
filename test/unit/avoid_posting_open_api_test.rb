# frozen_string_literal: true

require("test_helper")

class AvoidPostingOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of avoid posting entries") do
    setup { @avoid_posting = create(:avoid_posting) }

    should("match what's returned") do
      assert_matches_openapi(AvoidPosting, avoid_postings_path(format: :json))
      assert_matches_openapi(AvoidPostingVersion, avoid_posting_versions_path(format: :json))
    end

    should("only find versions by the ip address") do
      ip = @avoid_posting.versions.first.updater_ip_addr.to_s
      { ip => @avoid_posting.versions.pluck(:id), "192.0.2.1" => [] }.each do |ip_addr, ids|
        get_auth(avoid_posting_versions_path(format: :json), create(:admin_user), params: { search: { ip_addr: ip_addr } })

        assert_same_elements(ids, response.parsed_body.pluck("id"))
      end
    end
  end
end
