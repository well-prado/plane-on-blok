-- The entries of the sidebar a member pinned, hid or moved; one that Plane does not have changes nothing.
UPDATE workspace_members m SET updated_at = NOW(), preferences = m.preferences || jsonb_build_object('sidebar', COALESCE(m.preferences -> 'sidebar', '{}') || (
  SELECT COALESCE(jsonb_object_agg(e.item ->> 'key', COALESCE(m.preferences #> ARRAY['sidebar', e.item ->> 'key'], '{}')
    || known_settings(e.item, '{"is_pinned": true, "sort_order": 0}')), '{}')
  FROM jsonb_array_elements(CASE WHEN jsonb_typeof(:entries::jsonb) = 'array' THEN :entries::jsonb ELSE '[]' END) e (item)
  JOIN sidebar_entries('{}') s ON s.key = e.item ->> 'key'))
WHERE m.workspace_id = :workspace::uuid AND m.user_id = :user::uuid
