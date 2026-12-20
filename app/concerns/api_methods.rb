# frozen_string_literal: true

module ApiMethods
  class NotVisibleError < StandardError; end
  extend(ActiveSupport::Concern)

  module ClassMethods
    def available_includes
      []
    end

    # the types of api attributes that aren't columns, plugins can add theirs to core models too
    # replace: is for models that build what the api returns themselves, the blocks are then all there is.
    # except: gives fields to leave out, like the ones of features that are turned off
    def openapi_schema(replace: false, except: nil, &block)
      @openapi_schema_options = { replace: replace, except: except } if replace || except
      openapi_schemas << block if block
    end

    def openapi_schema_options
      ancestors.each do |owner|
        options = owner.instance_variable_get(:@openapi_schema_options) if owner.is_a?(Class)
        return options if options
      end
      {}
    end

    def openapi_schemas
      @openapi_schemas ||= []
    end

    def multiple_includes
      reflections.select { |_, v| v.macro == :has_many }.keys.map(&:to_sym)
    end

    def associated_models(name)
      if reflections[name].options[:polymorphic]
        reflections[name].active_record.try(:model_types) || []
      else
        [reflections[name].class_name]
      end
    end
  end

  delegate(:available_includes, to: :class)

  def self.policy_for(user, object)
    Pundit.policy(user, object) || ApplicationPolicy.new(user, object)
  end

  def self.api_name(attribute)
    attribute.to_s.delete("?").delete_prefix("apionly_")
  end

  def process_api_attributes(options, underscore: false)
    options[:methods] ||= []
    attributes, methods = ApiMethods.policy_for(options[:user], self).api_attributes.partition { |attr| has_attribute?(attr) }
    methods += options[:methods]
    if underscore && options[:only].blank?
      options[:only] = attributes + methods
    else
      options[:only] ||= attributes + methods
    end

    attributes &= options[:only]
    methods &= options[:only]

    options[:only] = attributes
    options[:methods] = methods

    options.delete(:methods) if options[:methods].empty?
    options
  end

  def serializable_hash(options = {})
    # Rails 8.0+ may hand us a frozen options hash (e.g. reused internally for template lookup
    # caching when rendering through `respond_with`/`responders`), and we mutate this hash
    # throughout this method, so always work off of our own mutable copy.
    options = (options || {}).dup
    options[:user] ||= CurrentUser.user || User.anonymous
    return :not_visible unless visible?(options[:user])
    if options[:only].is_a?(String)
      options.delete(:methods)
      options.delete(:include)
      options.merge!(ParameterBuilder.serial_parameters(options[:only], self, options))
      if options[:only].include?("_")
        options[:only].delete("_")
        options = process_api_attributes(options, underscore: true)
      end
    else
      options = process_api_attributes(options)
    end
    options[:only] += [SecureRandom.hex(6)]

    hash = super
    hash.transform_keys! { |key| ApiMethods.api_name(key) }
    deep_reject_hash(hash) { |_, v| v == :not_visible }
  end

  def visible?(_user)
    true
  end

  def deep_reject_hash(hash, &block)
    hash.each_with_object({}) do |(key, value), result|
      if value.is_a?(Hash)
        result[key] = deep_reject_hash(value, &block)
      elsif value.is_a?(Array)
        result[key] = value.map { |v| v.is_a?(Hash) ? deep_reject_hash(v, &block) : v }.reject { |i| block.call(nil, i) }
      elsif !block.call(key, value)
        result[key] = value
      end
    end
  end
end
