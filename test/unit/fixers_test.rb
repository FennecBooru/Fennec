# frozen_string_literal: true

require("test_helper")

class FixersTest < ActiveSupport::TestCase
  should("work when upgrading a site from before post deletions") do
    migrations = YiffSpace::MigrationSync.migration_context.migrations.select { |migration| migration.version > 20_261_109_140_000 }
    fixers = YiffSpace::FixTracker.all_fixes.select { |name| YiffSpace::FixTracker.key_for(name).first > 250 }
    YiffSpace::MigrationSync.stubs(:pending_migrations).returns(migrations)
    YiffSpace::FixTracker.stubs(:pending).returns(fixers)
    plan = YiffSpace::MigrationSync.plan.map { |step| step.kind == :fix ? step.ref.to_i : step.ref.version }

    assert_operator(plan.index(20_261_213_120_937), :<, plan.index(256))
    assert_operator(plan.index(256), :<, plan.index(20_261_213_122_415))
    # these use models that need the newest columns
    [263, 264, 265].each { |id| assert_operator(plan.index(20_261_224_120_702), :<, plan.index(id)) }
  end

  should("fill in the search text of old comments") do
    comment = create(:comment)
    Comment.where(id: comment.id).update_all("body_tsv = NULL")
    YiffSpace::FixTracker.run!(YiffSpace::FixTracker.fix_path("266_backfill_comment_body_tsv"))

    assert_not(Comment.where(id: comment.id).exists?("body_tsv IS NULL"))
  end
end
