# frozen_string_literal: true

# Documents the action defined after it, like sig does for types. See OpenApi::Operation for what the block can use.
#
# openapi("Delete Pool", "You must be Janitor+.") do
#   returns(204)
#   errors(403, 404)
# end
# def destroy
module OpenApi
  module Documentable
    Definition = Struct.new(:summary, :description, :options, :block)

    # tag: the section it's listed in
    # login: if it can't be used anonymously, defaults to anything other than GET
    # verb: the only one to list, for when it's also a page
    # path: the only one to list, for when it has more than one
    def openapi(summary, description = nil, **options, &block)
      options.assert_valid_keys(:tag, :login, :verb, :path)
      raise(ArgumentError, "#{name}: \"#{@openapi_pending.summary}\" isn't followed by a method") if @openapi_pending
      @openapi_pending = Definition.new(summary, description, options, block)
    end

    def openapi_definitions
      @openapi_definitions ||= {}
    end

    # for actions that are only pages, so they aren't listed as undocumented
    def openapi_skip(*actions)
      openapi_skipped.concat(actions.map(&:to_sym))
    end

    def openapi_skipped
      @openapi_skipped ||= []
    end

    def method_added(method_name)
      super
      return unless @openapi_pending
      openapi_definitions[method_name] = @openapi_pending
      @openapi_pending = nil
    end

    def self.skipped?(controller, action)
      controller.ancestors.any? { |owner| owner.singleton_class.include?(Documentable) && owner.openapi_skipped.include?(action.to_sym) }
    end

    # actions can also be from a parent or an included module
    def self.find(controller, action)
      controller.ancestors.each do |owner|
        definition = owner.openapi_definitions[action.to_sym] if owner.singleton_class.include?(Documentable)
        return definition if definition
      end
      nil
    end
  end
end
