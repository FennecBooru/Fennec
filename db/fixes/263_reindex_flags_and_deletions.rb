#!/usr/bin/env ruby
# frozen_string_literal: true

require(File.expand_path(File.join(File.dirname(__FILE__), "..", "..", "config", "environment")))

# the models need the newest columns
requires_migration!("20261224120702")

# for order:deleted, and the flag metatags
return if DocumentStore.sql_search?

store = Post.document_store
store.client.indices.put_mapping(index: store.index_name, body: { properties: store.index[:mappings][:properties].slice(:deleted_at, :flagged_at, :flaggers, :flag_reasons, :flag_notes) })

posts = Post.where(id: PostDeletion.active.select(:post_id)).or(Post.where(id: PostFlag.unresolved.select(:post_id)))
posts.in_batches { |batch| store.import(query: { id: batch.ids }) }
