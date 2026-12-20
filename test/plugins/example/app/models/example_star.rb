# frozen_string_literal: true

class ExampleStar < ApplicationRecord
  belongs_to_user(:creator, ip: true)
  belongs_to(:post)
  resolvable(:destroyer)

  validate(:validate_limit, on: :create)
  after_commit(-> { post.update_index })

  modactions(:example_star)
    .add(:delete, :destroyer, on: :destroy) { { user_id: creator_id, example_note: note } }

  def validate_limit
    limit = AdminConfig.example_star_limit
    errors.add(:base, "You can only star #{limit} posts") if ExampleStar.for_creator(creator_id).count >= limit
  end

  def self.prune!
    where(note: "prune").delete_all
  end
end
