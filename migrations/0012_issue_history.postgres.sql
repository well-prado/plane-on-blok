-- A comment and a change of a work item, as Plane's web app reads them in its history.
CREATE FUNCTION comment_answer(c issue_comments) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(c)) || jsonb_build_object('issue', c.issue_id, 'project', c.project_id, 'workspace', c.workspace_id, 'actor', c.actor_id,
    'actor_detail', (SELECT user_answer(u) FROM users u WHERE u.id = c.actor_id),
    'comment_reactions', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'comment', r.comment_id, 'actor', r.actor_id, 'reaction', r.reaction,
      'created_at', plane_time(r.created_at)) ORDER BY r.created_at), '[]') FROM comment_reactions r WHERE r.comment_id = c.id))
$$;

-- A change of state is stored by the states' ids and read by their names, the ids beside them.
CREATE FUNCTION activity_answer(a issue_activities) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', a.id, 'verb', a.verb, 'field', a.field, 'comment', a.comment, 'issue', a.issue_id, 'actor', a.actor_id,
    'old_value', COALESCE(was.name, a.old_value), 'new_value', COALESCE(now.name, a.new_value),
    'old_identifier', was.id, 'new_identifier', now.id, 'created_at', plane_time(a.created_at),
    'actor_detail', (SELECT user_answer(u) FROM users u WHERE u.id = a.actor_id))
  FROM (SELECT) one
  LEFT JOIN states was ON a.field = 'state' AND was.id::text = a.old_value
  LEFT JOIN states now ON a.field = 'state' AND now.id::text = a.new_value
$$;

CREATE FUNCTION strip_tags(html TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(html, '<[^>]+>', '', 'g')
$$;
