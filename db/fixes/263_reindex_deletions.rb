#!/usr/bin/env ruby
# frozen_string_literal: true

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))

# for order:deleted
return if DocumentStore.sql_search?

store = Post.document_store
store.client.indices.put_mapping(index: store.index_name, body: { properties: store.index[:mappings][:properties].slice(:deleted_at) })

Post.where(id: PostDeletion.active.select(:post_id)).in_batches { |batch| store.import(query: { id: batch.ids }) }
