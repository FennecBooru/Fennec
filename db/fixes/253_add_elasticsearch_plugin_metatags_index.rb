#!/usr/bin/env ruby
# frozen_string_literal: true

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))

mappings = Post.document_store.index[:mappings]
Post.document_store.client.indices.put_mapping(index: Post.document_store.index_name, body: {
  dynamic_templates: mappings[:dynamic_templates],
  properties:        { plugin_metatags: mappings[:properties][:plugin_metatags] },
})
