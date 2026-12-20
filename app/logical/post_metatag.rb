# frozen_string_literal: true

# Search metatags added by plugins, the ones in TagQuery are built in. Posts need to be reindexed after adding one.
#
# PostMetatag.define("stars", type: :integer, sql: "(SELECT COUNT(*) FROM stars WHERE stars.post_id = posts.id)")
#
# makes stars:5, stars:>5, order:stars, and order:stars_asc work. The sql gives the value for a post, both when indexing
# and when searching with sql, and can only use the posts table outside of subqueries.
class PostMetatag
  INDEX_FIELD = "plugin_metatags"
  # the casts keep the indexed json values the right type
  TYPES = { integer: "bigint", float: "float8", boolean: "boolean", keyword: "text" }.freeze
  ELASTIC_TYPES = { integer: "long", float: "float", boolean: "boolean", keyword: "keyword" }.freeze
  FORM_TYPES = { integer: :range, float: :range, boolean: :boolean, keyword: :text }.freeze

  Definition = Struct.new(:name, :type, :sql, :label, :hint, :order) do
    def field
      "#{INDEX_FIELD}.#{name}"
    end

    def index_sql
      cast = "(#{sql})::#{TYPES.fetch(type)}"
      type == :keyword ? "lower(#{cast})" : cast
    end

    # the opensearch clause for a searched value, nil if it isn't valid
    def clause(value)
      case type
      when :integer, :float then ElasticQueryBuilder.range_relation(ParseValue.range(value, type), field)
      when :boolean then boolean_clause(value.downcase == "true")
      when :keyword then keyword_clause(value.downcase)
      end
    end

    def order_clause(direction)
      elastic_type = ELASTIC_TYPES.fetch(type)
      return { field => { order: direction, missing: :_last, unmapped_type: elastic_type } } unless %i[integer float].include?(type)
      ElasticQueryBuilder.order_missing(field, direction, elastic_type.to_sym, unmapped_type: elastic_type)
    end

    private

    # posts without a value count as false
    def boolean_clause(value)
      clause = { term: { field => true } }
      value ? clause : { bool: { must_not: [clause] } }
    end

    def keyword_clause(value)
      case value
      when "any" then { exists: { field: field } }
      when "none" then { bool: { must_not: [{ exists: { field: field } }] } }
      when /\*/ then { wildcard: { field => value.squeeze("*") } }
      else { term: { field => value } }
      end
    end
  end

  class_attribute(:definitions, instance_accessor: false, default: {})

  def self.define(name, type:, sql:, label: name.titleize, hint: nil, order: true)
    raise(ArgumentError, "Invalid metatag name: #{name}") unless name.match?(/\A[a-z][a-z_]*\z/)
    raise(ArgumentError, "Unknown metatag type: #{type}") unless TYPES.key?(type)
    raise(ArgumentError, "Metatag already defined: #{name}") if definitions.key?(name) || TagQuery::METATAGS.include?(name) || TagQuery::ORDER_METATAGS.include?(name)
    self.definitions = definitions.merge(name => Definition.new(name, type, sql, label, hint, order))
  end

  def self.find(name)
    definitions[name]
  end

  def self.names
    definitions.keys
  end

  def self.order_names
    definitions.values.select(&:order).flat_map { |metatag| [metatag.name, "#{metatag.name}_asc"] }
  end

  # the clause for an order: value, or nil if it isn't for one of these
  def self.order_clause(value)
    match = value.to_s.match(/\A(?<name>.+?)(?:_(?<direction>asc|desc))?\z/)
    metatag = match && find(match[:name])
    metatag.order_clause(match[:direction]&.to_sym || :desc) if metatag&.order
  end

  # { post id => { name => value } }
  def self.index_values(post_ids)
    return {} if definitions.empty?
    columns = definitions.values.map { |metatag| Arel.sql(metatag.index_sql) }
    Post.unscoped.where(id: post_ids).pluck(:id, *columns).to_h { |id, *values| [id, names.zip(values).to_h] }
  end

  # for DocumentStore::SQLQuery
  def self.sql_definition(name)
    metatag = find(name)
    { type: metatag.type, sql: metatag.index_sql } if metatag
  end

  def self.form_fields
    definitions.values.map do |metatag|
      PostSearch::Fields::Field.new(type: FORM_TYPES.fetch(metatag.type), category: "Misc", metatag: metatag.name.to_sym, name: metatag.label, hint: metatag.hint, negatable: metatag.type != :boolean, input_options: {})
    end
  end
end
