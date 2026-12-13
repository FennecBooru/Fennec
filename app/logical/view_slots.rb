# frozen_string_literal: true

# Places in pages that plugins can render their own partials in.
#
# ViewSlots.add(:post_sidebar, "stars/post_sidebar", feature: :stars)
module ViewSlots
  # the slots, and the locals their partials are given
  SLOTS = {
    head:                %i[],
    main_links:          %i[],
    home:                %i[],
    post_sidebar:        %i[post],
    post_options:        %i[post], # list items
    post_history:        %i[post], # list items
    post_controls:       %i[post],
    post_bottom:         %i[post],
    user_profile:        %i[user],
    moderator_dashboard: %i[],
  }.freeze
  Entry = Struct.new(:partial, :feature, :visible) do
    def visible?(user)
      return false if feature && !Feature.available?(feature, user)
      visible.nil? || visible.call(user)
    end
  end

  mattr_accessor(:entries, default: {})

  # visible: is a lambda taking the user, feature: hides it while that feature isn't available to the user
  def self.add(slot, partial, feature: nil, visible: nil)
    raise(ArgumentError, "Unknown slot: #{slot}") unless SLOTS.key?(slot)
    Feature.find(feature) if feature
    self.entries = entries.merge(slot => entries.fetch(slot, []) + [Entry.new(partial, feature, visible)])
  end

  def self.partials_for(slot, user)
    raise(ArgumentError, "Unknown slot: #{slot}") unless SLOTS.key?(slot)
    entries.fetch(slot, []).select { |entry| entry.visible?(user) }.map(&:partial)
  end
end
