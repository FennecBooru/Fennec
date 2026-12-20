# frozen_string_literal: true

require("test_helper")

class StaticPageTest < ActionDispatch::IntegrationTest
  setup do
    @pages = StaticPage.pages
    @user = create(:user)
    @admin = create(:admin_user)
  end

  teardown { StaticPage.pages = @pages }

  def create_wiki(title, body)
    create(:wiki_page, title: title, body: body, creator: create(:owner_user))
  end

  should("show every page") do
    StaticPage.pages.each_value do |page|
      stub_admin_config(Feature.find(page.feature).column, true) if page.feature
      create_wiki(AdminConfig.public_send(page.setting), "the text of #{page.name}")
      get(static_page_path(page.name))

      assert_response(:success, page.name)
      assert_select("body.c-static.a-page.p-#{page.name.dasherize} #a-page", /the text of #{page.name}/)
      assert_select("title", /#{page.title}/)
    end
  end

  should("use the wiki page from the config") do
    stub_admin_config(:contact_wiki_page, "help:other")
    get("/static/contact")

    assert_select("body.p-contact #a-page", /The wiki page "help:other" was not found/)
    wiki = create_wiki("help:other", "something")
    get("/static/contact")

    assert_select("body.p-contact #a-page .dtext-container", "something")
    assert_select("a[href='#{edit_wiki_page_path(wiki)}']", count: 0)
    get_auth("/static/contact", @admin)

    assert_select("a[href='#{edit_wiki_page_path(wiki)}']")
  end

  should("add a setting for the wiki page") do
    options = AdminConfig.plugin_options
    StaticPage.define("test_page", title: "Test", wiki_page: "help:test", after: "staff_wiki_page")

    assert_equal("help:test", AdminConfig.test_page_wiki_page)
    names = AdminConfig::Fields.all_fields.select { |field| field.category == "Wiki Pages" }.map(&:attribute)

    assert_equal(1, names.index(:test_page_wiki_page) - names.index(:staff_wiki_page))
    get("/static/test_page")

    assert_select("body.p-test-page #a-page", /"help:test" was not found/)
    stub_admin_config(:test_page_wiki_page, "help:other")
    get("/static/test_page")

    assert_select("body.p-test-page #a-page", /"help:other" was not found/)
    # nothing to position
    assert_raises(ArgumentError) { StaticPage.define("test_other", title: "Test", after: "contact_wiki_page") }
  ensure
    AdminConfig.plugin_options = options
    %w[test_page_wiki_page test_page_wiki_page? test_page_wiki_page=].each { |method| AdminConfig.remove_method(method) }
  end

  should("be hidden when their feature is off") do
    StaticPage.define("test_page", title: "Test", setting: "contact_wiki_page", feature: :pools)
    get("/static/test_page")

    assert_response(:success)
    stub_admin_config(:enable_pools, false)
    get_auth("/static/test_page", @user)

    assert_response(:not_found)
    get_auth("/static/test_page", @admin)

    assert_response(:not_implemented)
  end

  should("give a 404 for unknown pages, without replacing other ones") do
    get("/static/nonexistent")

    assert_response(:not_found)
    get("/static/keyboard_shortcuts")

    assert_response(:success)
    assert_select("body.a-keyboard-shortcuts #a-keyboard-shortcuts")
    assert_select("body[class*='p-']", count: 0)
  end

  should("need a valid, unused name") do
    ["contact", "theme", "Bad Name", "a/b"].each do |name|
      assert_raises(ArgumentError, name) { StaticPage.define(name, title: "Test") }
    end
    assert_raises(ArgumentError) { StaticPage.define("test_page", title: "Test", feature: :nonexistent) }
  end
end
