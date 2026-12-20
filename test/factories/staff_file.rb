# frozen_string_literal: true

FactoryBot.define do
  factory(:staff_file) do
    creator(factory: :janitor_user)
    file { Rack::Test::UploadedFile.new(Rails.root.join("test/fixtures/files/test.jpg"), "image/jpeg") }
  end
end
