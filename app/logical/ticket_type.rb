# frozen_string_literal: true

# What can be reported, and who can see the reports. Plugins can add their own with TicketType.define,
# and need tickets/types/_<model> and tickets/new_types/_<model> partials to go with it.
#
# Permissions Table
#
# |       Type       |      Can Create     |    Details Visible   |
# |:----------------:|:-------------------:|:--------------------:|
# |      Artist      |         Any         |  Janitor+ / Creator  |
# |     Character    |         Any         |  Janitor+ / Creator  |
# |      Comment     |       Visible       | Moderator+ / Creator |
# |       PrivateMessage      | Visible & Recipient | Moderator+ / Creator |
# |    Forum Post    |       Visible       | Moderator+ / Creator |
# |       Pool       |         Any         |  Janitor+ / Creator  |
# |       Post       |         Any         |  Janitor+ / Creator  |
# | Post Replacement |       Visible       |  Janitor+ / Creator  |
# |     Post Set     |       Visible       | Moderator+ / Creator |
# |        Tag       |         Any         |  Janitor+ / Creator  |
# |       User       |         Any         |  *Janitor+ / Creator |
# |     Wiki Page    |         Any         |  Janitor+ / Creator  |
# |       Other      |         None        | Moderator+ / Creator |
#
# * Janitor+ can see details if the creator is Janitor+ or the ticket is a commendation, else Moderator+
class TicketType
  JANITOR = ->(user) { user.is_janitor? || user.is?(creator_id) }
  MODERATOR = ->(user) { user.is_moderator? || user.is?(creator_id) }
  VISIBLE = ->(user) { model&.visible?(user) }

  # All procs are executed in the context of the ticket
  #
  # view: if the ticket can be viewed
  # create: if a ticket can be created for the model
  # target: the target name sent to the bot
  # accused: the id of the user being reported
  Definition = Struct.new(:name, :view, :create, :target, :accused)

  class_attribute(:definitions, instance_accessor: false, default: {})

  def self.build(name, view: MODERATOR, create: VISIBLE, target: -> { model&.creator_name }, accused: -> {})
    Definition.new(name, view, create, target, accused)
  end

  def self.define(name, **)
    raise(ArgumentError, "Ticket type already defined: #{name}") if definitions.key?(name)
    self.definitions = definitions.merge(name => build(name, **))
  end

  def self.names
    definitions.keys
  end

  def self.find(name)
    definitions.fetch(name, DEFAULT)
  end

  DEFAULT = build(nil)

  define("Artist", view: JANITOR)
  define("Character", view: JANITOR)
  define("Comment", accused: -> { model.creator_id })
  define("PrivateMessage", create: ->(user) { model&.visible?(user) && model.to_id == user.id }, target: -> { model&.from_name }, accused: -> { model.from_id })
  define("ForumPost", accused: -> { model.creator_id })
  define("Pool", view: JANITOR, target: -> { model&.name })
  define("Post", view: JANITOR, target: -> { model&.uploader_name })
  define("PostReplacement", view: JANITOR, accused: -> { model.creator_id })
  define("PostSet")
  define("Tag", view: JANITOR)
  define("User", view: ->(user) { user.is_moderator? || user.is?(creator_id) || (user.is_janitor? && (report_type == "commendation" || creator.is_janitor?)) }, target: -> { model&.name }, accused: -> { model_id })
  define("WikiPage", view: JANITOR, target: -> { model&.title })
end
