-- The ones an answer to a new relation names, as the work item sees them.
SELECT COALESCE(jsonb_agg(r.answer ORDER BY r.at), '[]') AS related
FROM related_issues(:issue::uuid) r, (SELECT :body::jsonb AS body) new
WHERE r.kind = COALESCE(NULLIF(new.body ->> 'relation_type', ''), 'relates_to')
  AND (CASE WHEN jsonb_typeof(new.body -> 'issues') = 'array' THEN new.body -> 'issues' ELSE jsonb_build_array(new.body -> 'related_issue') END) ? (r.answer ->> 'id')
