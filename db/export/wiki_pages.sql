SELECT wiki_pages.id,
       wiki_pages.creator_id,
       wiki_pages.title,
       wiki_pages.body,
       wiki_pages.protection_level,
       wiki_pages.created_at,
       wiki_pages.updated_at,
       wiki_pages.updater_id,
       wiki_pages.parent,
       wiki_pages.featured_posts
FROM public.wiki_pages ORDER BY wiki_pages.id ASC
