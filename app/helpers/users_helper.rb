# frozen_string_literal: true

module UsersHelper
  # device sections are stored in the browser, and are the only ones logged out users see
  SettingsSection = Struct.new(:key, :label, :device) do
    def device? = device == true
  end

  # the first one is the default, each renders users/partials/edit/_<key>
  SETTINGS_SECTIONS = [
    SettingsSection.new("account", "Account"),
    SettingsSection.new("profile", "Profile"),
    SettingsSection.new("posts", "Posts"),
    SettingsSection.new("filtering", "Filtering"),
    SettingsSection.new("messages", "Messages"),
    SettingsSection.new("interface", "Interface"),
    SettingsSection.new("appearance", "Appearance", true),
    SettingsSection.new("device", "Device", true),
    SettingsSection.new("developer", "Developer"),
  ].freeze

  # the tabs of the old layout, so old links still go somewhere close
  LEGACY_SETTINGS_SECTIONS = {
    "basic"       => "account",
    "advanced"    => "posts",
    "enhancement" => "posts",
    "security"    => "account",
  }.freeze

  def settings_sections
    return SETTINGS_SECTIONS.select(&:device?) if CurrentUser.user.is_anonymous?
    SETTINGS_SECTIONS
  end

  def active_settings_section(key)
    key = LEGACY_SETTINGS_SECTIONS.fetch(key, key)
    settings_sections.find { |section| section.key == key } || settings_sections.first
  end

  # search: extra words to find it by, the label and hint are always searched
  # kind: inline for toggles, bigtext for text areas, with-button for a single link
  def settings_entry(group, label, hint: nil, search: nil, kind: nil, &)
    body = capture(&)
    words = [label, hint, search].map { |text| strip_tags(text.to_s) }.join(" ").downcase.squish
    head = label.is_a?(String) ? ERB::Util.html_escape(label) : label
    content_tag("settings-entry", group: group, class: kind, search: words) do
      parts = [content_tag("settings-head", head), content_tag("settings-body", body)]
      parts << content_tag("settings-hint", hint) if hint.present?
      safe_join(parts)
    end
  end

  def settings_group(name, label)
    content_tag("settings-group", label, name: name)
  end

  def settings_toggle(form, attribute, **)
    form.input_field(attribute, as: :boolean, class: "st-toggle", **) + form.label(attribute, "!", class: "st-toggle", role: "switch")
  end

  def email_sig(user, purpose, expires = nil)
    EmailLinkValidator.generate(user.id.to_s, purpose, expires)
  end

  def email_activation_sig(user)
    EmailLinkValidator.generate([user.id, user.email_verification_key], :activate, 48.hours)
  end

  def email_domain_search(email)
    return unless email.to_s.include?("@")

    domain = email.split("@").last
    link_to("»", users_path(search: { email_matches: "*@#{domain}" }))
  end

  # A level's name, colored like usernames are. Accepts an id, or a name like "Former Staff" or "former_staff"
  def user_level(level)
    level = User::Levels.name_to_id(level.to_s.parameterize(separator: "_")) unless level.is_a?(Integer)
    return "" if level.nil?
    name = User::Levels.id_to_name(level)
    tag.span(name, class: "with-style #{User::Levels.level_class(name)}")
  end

  def user_levels_for_select(min_level = User::Levels::MEMBER, max_level = User::Levels::OWNER, current: nil)
    User::Levels.hash.select do |_name, level|
      within_range = level >= min_level && (max_level.nil? || level <= max_level)
      is_current   = current && current == level
      within_range || is_current
    end
  end

  def user_level_select_tag(name, min_level = User::Levels::MEMBER, options = {}, current: nil)
    choices = [
      ["", ""],
      *user_levels_for_select(min_level, current: current),
    ]

    select_tag(name, options_for_select(choices, params[name].to_i), options)
  end

  def user_level_select(object, field, min_level = User::Levels::MEMBER)
    options = user_levels_for_select(min_level).to_a
    select(object, field, options)
  end

  def user_ld_json(user, viewer = CurrentUser.user)
    {
      "@type"                     => "Person",
      "name"                      => user.pretty_name,
      "identifier"                => user.id.to_s,
      "url"                       => user_url(user),
      "image"                     => (user.avatar.open_graph_image_url(viewer) if user.avatar&.visible?(viewer)),
      "agentInteractionStatistic" => {
        "@type"                => "InteractionCounter",
        "interactionType"      => "https://schema.org/WriteAction",
        "userInteractionCount" => user.post_upload_count,
      },
    }.compact
  end
end
