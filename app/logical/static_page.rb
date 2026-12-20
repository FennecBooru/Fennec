# frozen_string_literal: true

# Pages at /static/<name> that show a wiki page, which is picked in the admin config so staff can edit them
#
# StaticPage.define("star_policy", title: "Star Policy", wiki_page: "help:star_policy", feature: :stars)
#
# adds the star_policy_wiki_page setting, and is linked to with static_page_path("star_policy")
class StaticPage
  Definition = Struct.new(:name, :title, :setting, :feature, :partial) do
    def available?(user)
      feature.nil? || Feature.available?(feature, user)
    end

    def wiki
      WikiPage.safe_wiki(AdminConfig.public_send(setting))
    end
  end

  class_attribute(:pages, instance_accessor: false, default: {})

  # wiki_page: is the default for the setting, which is added if this is given. options are for the setting, like after:
  # setting: is for when it isn't named after the page
  # feature: gives non staff a 404 while that feature is off
  # partial: is shown after the text, for adding to it or the secondary links
  def self.define(name, title:, wiki_page: nil, setting: "#{name}_wiki_page", feature: nil, partial: nil, **options)
    raise(ArgumentError, "Invalid static page name: #{name}") unless name.match?(/\A[a-z][a-z0-9_]*\z/)
    raise(ArgumentError, "Static page already defined: #{name}") if pages.key?(name) || StaticController.method_defined?(name)
    raise(ArgumentError, "Options are only for new settings: #{options.keys.join(', ')}") if options.any? && wiki_page.nil?
    Feature.find(feature) if feature
    AdminConfig.define_option(setting, type: :text, default: wiki_page, category: "Wiki Pages", **options) if wiki_page
    self.pages = pages.merge(name => Definition.new(name, title, setting, feature, partial))
  end

  def self.find(name)
    pages[name]
  end

  # these have their own columns
  define("privacy", title: "Privacy Policy", setting: "privacy_policy_wiki_page")
  define("terms_of_service", title: "Terms of Service")
  define("contact", title: "Contact")
  define("staff", title: "Staff")
  define("takedown", title: "Takedown Policy", feature: :takedowns)
  define("avoid_posting", title: "Avoid Posting List", setting: "avoid_posting_notice_wiki_page", feature: :avoid_posting, partial: "avoid_postings/static_page")
end
