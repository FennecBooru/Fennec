# frozen_string_literal: true

require("test_helper")

class ExamplePluginTest < ActionDispatch::IntegrationTest
  setup do
    @user = create(:user, created_at: 2.weeks.ago)
    @mod = create(:moderator_user)
    @post = create(:post)
  end

  should("serve its pages") do
    assert_difference("ExampleStar.count", 1) do
      post_auth(example_stars_path, @user, params: { example_star: { post_id: @post.id, note: "abc" } })
    end
    get_auth(example_stars_path, @user)

    assert_response(:success)
    assert_select("h1", "Example Stars")
    get_auth(post_path(@post), @user)

    assert_select("#example-stars", "Stars: 1")
    get_auth(site_map_path, @user)

    assert_select("a[href='/example_stars']", "Stars")
    get("/some/unknown/page")

    assert_response(:not_found)
  end

  should("use its settings") do
    create_list(:example_star, 2, creator: @user)

    assert_not(build(:example_star, creator: @user).valid?)
    stub_admin_config(:example_star_limit, 3)

    assert_predicate(build(:example_star, creator: @user), :valid?)
  end

  should("be completely disabled") do
    stub_admin_config(:enable_example_stars, false)

    assert_feature_unavailable([example_stars_path], as: @user)
    get_auth(post_path(@post), @user)

    assert_response(:success)
    assert_select("#example-stars", count: 0)
    get_auth(site_map_path, @user)

    assert_select("a[href='/example_stars']", count: 0)
    assert_not(Ticket.new(model: create(:example_star), creator: @user).can_create_for?(@user))
  end

  should("be searchable") do
    reset_post_index
    post = create(:post)
    create(:post)
    create(:example_star, post: post)

    assert_equal([post.id], Post.tag_match("examplestars:>0", @user).map(&:id))
    assert_equal([post.id], with_sql_search { Post.tag_match("examplestars:>0", @user).map(&:id) })
  end

  should("run a job when an option changes") do
    assert_enqueued_with(job: AdminConfigUpdateJob, args: ["example_star_limit", 0]) do
      AdminConfig.instance.update!(example_star_limit: 0, updater: create(:owner_user))
    end
    stub_admin_config(:example_star_limit, 1)
    star = create(:example_star, note: "prune")
    stub_admin_config(:example_star_limit, 0)
    AdminConfigUpdateJob.perform_now("example_star_limit", 0)

    assert_not(ExampleStar.exists?(star.id))
  end

  should("work with automod") do
    create(:automod_rule, targets: %w[example_stars])

    assert_difference("Ticket.count", 1) do
      perform_enqueued_jobs(only: AutomodCheckJob) { create(:example_star, creator: @user, note: "forbidden word") }
    end
  end

  should("work with tickets") do
    star = create(:example_star, creator: @user, note: "forbidden word")
    get_auth(ticket_path(create(:ticket, creator: @user, model: star)), @mod)

    assert_response(:success)
    assert_select("td", "forbidden word")
    get_auth(new_ticket_path(ticket: { model_type: "ExampleStar", model_id: star.id }), @user)

    assert_response(:success)
  end

  should("work with mod actions and maintenance") do
    star = create(:example_star, creator: @user, note: "forbidden word")
    delete_auth(example_star_path(star), @mod)

    assert_equal("Deleted star ##{star.id} by \"#{@user.name}\":/users/#{@user.id} (forbidden word)", ModAction.last.format_text)
    create(:example_star, note: "prune")
    assert_difference("ExampleStar.count", -1) { Maintenance.daily }
  end
end
