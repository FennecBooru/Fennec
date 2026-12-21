# frozen_string_literal: true

module TitleHelper
  def get_title
    return AdminConfig.instance.app_name if current_page?(root_path)
    return "#{content_for(:page_title)} - #{AdminConfig.instance.app_name}" if content_for?(:page_title)
    ""
  end

  def get_description
    content_for_text(:page_description)&.truncate(250)
  end

  # content_for values are escaped html with surrounding whitespace
  def content_for_text(name)
    return unless content_for?(name)
    CGI.unescapeHTML(strip_tags(content_for(name))).squish.presence
  end
end
