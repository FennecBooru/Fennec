# frozen_string_literal: true

FactoryBot.define do
  factory(:avoid_posting) do
    transient do
      artist { association(:artist) }
    end

    creator(factory: %i[owner_user])
    tag { Tag.find_by!(name: artist.name) }

    factory(:character_avoid_posting) do
      tag { association(:character_tag) }
    end
  end
end
