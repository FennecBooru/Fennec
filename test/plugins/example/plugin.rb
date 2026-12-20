# frozen_string_literal: true

# Uses everything plugins can add, so the tests notice if something stops working
Fennec::Plugin.define("example") do
  title("Example Stars")
  authors("FennecBooru")
  version("1.0.0")
  tables("example_stars")

  register do
    AdminConfig.define_option("enable_example_stars", type: :boolean, default: true, label: "Enable Stars", category: "Example")
    AdminConfig.define_option("example_star_limit", type: :integer, default: 2, category: "Example", on_change: ->(value) { ExampleStar.prune! if value == 0 })
    Feature.define(:example_stars, metatags: %w[examplestars], models: %w[ExampleStar])
    PostMetatag.define("examplestarred", type: :boolean, sql: "EXISTS (SELECT 1 FROM example_stars WHERE example_stars.post_id = posts.id)")
    PostMetatag.define("examplestars", type: :integer, sql: "(SELECT COUNT(*) FROM example_stars WHERE example_stars.post_id = posts.id)")
    ModAction.register(:example_star_delete, text: ->(mod, user) { "Deleted star ##{mod.subject_id} by #{user} (#{mod.example_note})" }, json: %i[user_id example_note], values: %i[example_note])
    TicketType.define("ExampleStar", view: TicketType::JANITOR, accused: -> { model.creator_id })
    AutomodTarget.define("example_stars", text: ->(star) { star.note }, feature: :example_stars)
    ExampleStar.after_commit(-> { AutomodRule.check_later(self, %i[example_stars], creator) }, on: :create)
    SiteMap.section("Example") { link("Stars", feature: :example_stars) { example_stars_path } }
    ViewSlots.add(:post_sidebar, "example_stars/post_sidebar", feature: :example_stars)
    Maintenance.register(:daily, "example_stars") { ExampleStar.prune! }
  end
end
