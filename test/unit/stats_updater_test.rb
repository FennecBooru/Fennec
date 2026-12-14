# frozen_string_literal: true

require("test_helper")

class StatsUpdaterTest < ActionDispatch::IntegrationTest
  should("work without any posts") do
    UploadMediaAsset.delete_all
    stats = StatsUpdater.run!

    %i[total_file_size posts_file_size variants_file_size average_file_size].each { |stat| assert_equal(0, stats[stat], stat) }
    get(stats_path)

    assert_response(:success)
  end

  should("count the size of files") do
    create(:post)

    assert_operator(StatsUpdater.run![:total_file_size], :>, 0)
  end
end
