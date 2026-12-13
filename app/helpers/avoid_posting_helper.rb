# frozen_string_literal: true

module AvoidPostingHelper
  def link_to_avoid_posting_tag(avoid_posting)
    name = avoid_posting.tag_name
    link_to(name, avoid_posting.artist? ? artist_page_path(name) : posts_path(tags: name), class: tag_class(avoid_posting.tag))
  end

  def format_avoid_posting_list
    Cache.fetch(AvoidPosting.list_cache_key, expires_in: 1.day) do
      entries = AvoidPosting.enforced.includes(:tag, :artist).order("tags.name": :asc).group_by(&:category_id)
      text = ""
      AvoidPosting.categories.each do |category|
        next if entries[category.id].blank?
        text += "h2. #{category.header} [##{category.name}]\n"
        entries[category.id].group_by(&:header).each do |header, list|
          text += "h3. #{header} [##{anchor(category, header)}]\n"
          list.each do |dnp|
            text += "* #{dnp.all_names}"
            if dnp.pretty_details.present?
              text += " - #{dnp.pretty_details}"
            end
            text += "\n"
          end
          text += "\n"
        end
      end
      format_text(text)
    end
  end

  private

  # artists keep the plain letter anchors the list had before it covered other categories
  def anchor(category, header)
    letter = case header
             when "#"
               "number"
             when "?"
               "other"
             else
               header.downcase
             end
    category.id == TagCategory.artist ? letter : "#{category.name}-#{letter}"
  end
end
