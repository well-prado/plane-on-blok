-- The cycle and modules an edit names; what it leaves out stays.
UPDATE issues i SET draft_links = i.draft_links || jsonb_strip_nulls(jsonb_build_object('module_ids', new.body -> 'module_ids'))
  || CASE WHEN new.body ? 'cycle_id' THEN jsonb_build_object('cycle_id', NULLIF(new.body ->> 'cycle_id', '')) ELSE '{}' END
FROM (SELECT :body::jsonb AS body) new
WHERE i.id = :draft::uuid AND i.is_draft
