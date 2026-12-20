# frozen_string_literal: true

require("test_helper")

class SiteMapTest < ActiveSupport::TestCase
  def labels_for(user)
    SiteMap.sections_for(user).to_h { |section| [section[:title], section[:links].pluck(:label)] }
  end

  context("SiteMap") do
    should("resolve every link") do
      user = create(:owner_user)

      SiteMap.sections.each do |section|
        section.links.each do |link|
          assert_predicate(link.path(user), :present?, "#{section.title} #{link.label}")
        end
      end
    end

    should("hide links the user can't see") do
      labels = labels_for(User.anonymous)

      assert_includes(labels["Users"], "Sign Up")
      assert_nil(labels["Account"])
      assert_not_includes(labels["Posts"], "Disapprovals")
      assert_nil(labels["Admin"])
    end

    should("show staff links to staff") do
      user = create(:owner_user)
      labels = labels_for(user)

      assert_not_includes(labels["Users"], "Sign Up")
      assert_includes(labels["Account"], "Profile")
      assert_includes(labels["Admin"], "Admin Dashboard")
      assert_includes(SiteMap.sections_for(user).find { |s| s[:title] == "Account" }[:links], { label: "Profile", path: "/users/#{user.id}" })
    end

    should("add to existing sections") do
      count = SiteMap.sections.size
      tools = SiteMap.sections.find { |section| section.title == "Tools" }
      SiteMap.section("Tools") { link("Test") { "/test" } }

      assert_equal(count, SiteMap.sections.size)
      assert_includes(labels_for(User.anonymous)["Tools"], "Test")
    ensure
      tools.links.reject! { |link| link.label == "Test" }
    end

    should("put links and sections next to others") do
      tools = SiteMap.sections.find { |section| section.title == "Tools" }
      SiteMap.section("Tools") { link("Test", after: ["Nonexistent", "Domain Icons"]) { "/test" } }
      SiteMap.section("Test Section", before: "Tools") { link("Test") { "/test" } }
      labels = labels_for(User.anonymous)

      assert_equal(1, labels["Tools"].index("Test") - labels["Tools"].index("Domain Icons"))
      assert_equal(%w[Test], labels["Test Section"])
      assert_equal(1, labels.keys.index("Tools") - labels.keys.index("Test Section"))
    ensure
      tools.links.reject! { |link| link.label == "Test" }
      SiteMap.sections.reject! { |section| section.title == "Test Section" }
    end

    should("drop empty sections") do
      section = SiteMap::Section.new("Empty", [SiteMap::Link.new("Hidden", proc { posts_path }, nil, :index?, ->(_) { false })])
      SiteMap.sections << section

      assert_not_includes(labels_for(User.anonymous).keys, "Empty")
    ensure
      SiteMap.sections.delete(section)
    end
  end
end
