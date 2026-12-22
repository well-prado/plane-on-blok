-- Always one row: who reacted this way first, or only the reaction asked for when nobody did.
SELECT COALESCE((
  SELECT jsonb_build_object('id', r.id, 'comment', r.comment_id, 'actor', r.actor_id, 'reaction', r.reaction, 'created_at', plane_time(r.created_at))
  FROM comment_reactions r JOIN issue_comments c ON c.id = r.comment_id
  WHERE c.id::text = lower(:comment) AND c.project_id = :project::uuid AND r.reaction = :reaction
  ORDER BY r.created_at LIMIT 1
), jsonb_build_object('reaction', :reaction::text)) AS reaction
