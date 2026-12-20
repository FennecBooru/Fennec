# frozen_string_literal: true

require("test_helper")

class NoteOpenApiTest < ActionDispatch::IntegrationTest
  context("The api documentation of notes") do
    should("match what's returned") do
      note = create(:note)

      assert_matches_openapi(Note, notes_path(format: :json))
      assert_matches_openapi(Note, note_path(note, format: :json))
      assert_matches_openapi(NoteVersion, note_versions_path(format: :json))
    end

    should("match what's returned when creating and editing") do
      user = create(:trusted_user, created_at: 1.year.ago)
      attributes = { post_id: create(:post).id, x: 0, y: 0, width: 10, height: 10, body: "test", html_id: "1" }
      post_auth(notes_path(format: :json), user, params: { note: attributes })

      assert_response(:ok)
      assert_equal("1", response.parsed_body["html_id"])
      put_auth(note_path(response.parsed_body["id"], format: :json), user, params: { note: { body: "new" } })

      assert_response(:ok)
      assert_equal("new", response.parsed_body["body"])
    end
  end
end
