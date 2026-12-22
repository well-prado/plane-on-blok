-- What an editor that has seen the changes up to :after still lacks: the saved document when it is
-- newer, the changes after it, and the outside text or title nobody has brought into it yet.
-- A private page is its owner's alone.
SELECT p.id, COALESCE(l.seq, 0) AS seq, COALESCE(l.state_seq, 0) AS state_seq,
  CASE WHEN l.state_seq > COALESCE(:after::bigint, 0) THEN translate(encode(l.state, 'base64'), E'\n', '') END AS state,
  COALESCE((
    SELECT jsonb_agg(translate(encode(u.data, 'base64'), E'\n', '') ORDER BY u.seq)
    FROM page_live_updates u WHERE u.page_id = p.id AND u.seq > COALESCE(:after::bigint, 0)
  ), '[]') AS updates,
  CASE WHEN COALESCE(l.html_done, 0) < COALESCE(l.html_rev, 1)
    THEN jsonb_build_object('rev', COALESCE(l.html_rev, 1), 'value', p.description_html) END AS html,
  CASE WHEN COALESCE(l.name_done, 0) < COALESCE(l.name_rev, 1)
    THEN jsonb_build_object('rev', COALESCE(l.name_rev, 1), 'value', p.name) END AS name,
  :role::int >= 15 AND NOT p.is_locked AND p.archived_at IS NULL AS can_edit,
  p.is_locked, plane_time(p.archived_at) AS archived_at, p.access
FROM pages p LEFT JOIN page_live l ON l.page_id = p.id
WHERE p.id::text = lower(:page) AND p.project_id = :project::uuid AND (p.access = 0 OR p.owned_by::text = :user)
