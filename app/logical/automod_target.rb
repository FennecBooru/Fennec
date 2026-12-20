# frozen_string_literal: true

# The kinds of content AutoMod rules can check. Plugins can add their own with AutomodTarget.define, and
# need to call AutomodRule.check_later when the content is created or changed
class AutomodTarget
  # text: gets the text to check from the record
  # feature: the target can't be picked while the feature is off
  Definition = Struct.new(:name, :label, :hint, :feature, :text) do
    def available?
      feature.nil? || Feature.enabled?(feature)
    end
  end

  class_attribute(:definitions, instance_accessor: false, default: {})

  # the names are stored in the rules
  def self.define(name, text:, label: name.humanize(capitalize: false), hint: nil, feature: nil)
    raise(ArgumentError, "AutoMod target already defined: #{name}") if definitions.key?(name)
    self.definitions = definitions.merge(name => Definition.new(name, label, hint, feature, text))
  end

  def self.names
    definitions.keys
  end

  def self.available
    definitions.values.select(&:available?)
  end

  def self.text_for(record, name)
    definitions[name.to_s]&.text&.call(record)
  end

  define("comments", feature: :comments, text: ->(comment) { comment.body })
  define("forum_posts", feature: :forums, text: ->(forum_post) { forum_post.body })
  define("private_messages", label: -> { PrivateMessages.plural }, hint: "Title and body.", text: ->(private_message) { "#{private_message.title}\n#{private_message.body}" })
  define("usernames", hint: "On signup and name changes.", text: ->(user) { user.name })
  define("profile_text", hint: "About and art info.", text: ->(user) { [user.profile_about, user.profile_artinfo].compact_blank.join("\n") })
end
