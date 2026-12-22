-- What a published project shows to anyone with its link (/spaces).

CREATE TABLE comment_reactions (
  id UUID PRIMARY KEY,
  comment_id UUID NOT NULL REFERENCES issue_comments(id) ON DELETE CASCADE,
  actor_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  reaction TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (comment_id, actor_id, reaction)
);

-- The person behind a public vote, reaction or comment: never the email.
CREATE FUNCTION public_actor(u users) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', u.id, 'display_name', u.display_name, 'first_name', u.first_name, 'last_name', u.last_name,
    'avatar_url', NULLIF(u.avatar, ''), 'is_bot', u.is_bot
  )
$$;

-- The one definition of "on the board": every public read and write goes through it, so an issue that
-- is a draft, archived, in triage or of another project can be neither seen nor written to.
CREATE VIEW board_issues AS
SELECT
  b.anchor, b.is_comments_enabled, b.is_reactions_enabled, b.is_votes_enabled,
  i.id, i.workspace_id, i.project_id, i.sequence_id, i.name, i.description_html, i.priority, i.state_id, s.state_group,
  i.parent_id, i.estimate_point, i.start_date, i.target_date, i.sort_order, i.created_by, i.created_at, i.updated_at
FROM deploy_boards b
JOIN projects p ON p.id = b.project_id AND p.archived_at IS NULL
JOIN issues i ON i.project_id = p.id AND NOT i.is_draft AND i.archived_at IS NULL
JOIN states s ON s.id = i.state_id AND s.state_group <> 'triage';

-- An issue as Plane's Spaces app reads it, without its description (only the issue's own page has it).
CREATE FUNCTION public_issue(i board_issues) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', i.id, 'project_id', i.project_id, 'sequence_id', i.sequence_id, 'name', i.name, 'priority', i.priority,
    'state_id', i.state_id, 'state__group', i.state_group, 'parent_id', i.parent_id, 'estimate_point', i.estimate_point,
    'start_date', i.start_date, 'target_date', i.target_date, 'sort_order', i.sort_order, 'created_by', i.created_by,
    'created_at', i.created_at, 'updated_at', i.updated_at,
    'cycle_id', (SELECT c.cycle_id FROM cycle_issues c WHERE c.issue_id = i.id LIMIT 1),
    'module_ids', (SELECT COALESCE(jsonb_agg(m.module_id), '[]') FROM module_issues m WHERE m.issue_id = i.id),
    'label_ids', (SELECT COALESCE(jsonb_agg(l.label_id), '[]') FROM issue_labels l WHERE l.issue_id = i.id),
    'assignee_ids', (SELECT COALESCE(jsonb_agg(a.user_id), '[]') FROM issue_assignees a WHERE a.issue_id = i.id),
    'sub_issues_count', (SELECT COUNT(*) FROM board_issues c WHERE c.anchor = i.anchor AND c.parent_id = i.id),
    'link_count', (SELECT COUNT(*) FROM issue_links l WHERE l.issue_id = i.id),
    'attachment_count', (SELECT COUNT(*) FROM issue_attachments a WHERE a.issue_id = i.id),
    'vote_items', (SELECT COALESCE(jsonb_agg(jsonb_build_object('vote', v.vote, 'actor_details', public_actor(u)) ORDER BY v.created_at), '[]')
                   FROM issue_votes v JOIN users u ON u.id = v.actor_id WHERE v.issue_id = i.id),
    'reaction_items', (SELECT COALESCE(jsonb_agg(jsonb_build_object('reaction', r.reaction, 'actor_details', public_actor(u)) ORDER BY r.created_at), '[]')
                       FROM issue_reactions r JOIN users u ON u.id = r.actor_id WHERE r.issue_id = i.id)
  )
$$;

-- Comments people outside the team may read: the ones marked EXTERNAL, on an issue the board shows.
CREATE VIEW board_comments AS
SELECT i.anchor, i.is_reactions_enabled, c.id, c.issue_id, c.project_id, c.workspace_id, c.actor_id, c.comment_html,
  c.comment_stripped, c.access, c.created_at, c.updated_at
FROM board_issues i JOIN issue_comments c ON c.issue_id = i.id AND c.access = 'EXTERNAL'
WHERE i.is_comments_enabled;

CREATE FUNCTION public_comment(c issue_comments, viewer UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', c.id, 'issue', c.issue_id, 'project', c.project_id, 'workspace', c.workspace_id, 'actor', c.actor_id,
    'access', c.access, 'comment_html', c.comment_html, 'comment_stripped', c.comment_stripped, 'attachments', '[]'::jsonb,
    'created_at', c.created_at, 'updated_at', c.updated_at, 'created_by', c.actor_id, 'updated_by', c.actor_id,
    'actor_detail', (SELECT public_actor(u) FROM users u WHERE u.id = c.actor_id),
    'is_member', EXISTS (SELECT 1 FROM project_members m WHERE m.project_id = c.project_id AND m.user_id = viewer),
    'comment_reactions', (
      SELECT COALESCE(jsonb_agg(jsonb_build_object('id', r.id, 'comment', r.comment_id, 'reaction', r.reaction, 'actor_detail', public_actor(u))
                                ORDER BY r.created_at), '[]')
      FROM comment_reactions r JOIN users u ON u.id = r.actor_id WHERE r.comment_id = c.id)
  )
$$;

CREATE FUNCTION public_board(b deploy_boards) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', b.id, 'anchor', b.anchor, 'entity_name', 'project', 'entity_identifier', b.project_id, 'project', b.project_id,
    'workspace', b.workspace_id, 'inbox', b.inbox, 'created_at', b.created_at, 'updated_at', b.updated_at,
    'is_comments_enabled', b.is_comments_enabled, 'is_reactions_enabled', b.is_reactions_enabled, 'is_votes_enabled', b.is_votes_enabled,
    -- A board published before its layouts were kept shows Plane's defaults instead of nothing.
    'view_props', CASE WHEN b.view_props = '{}'::jsonb THEN '{"list": true, "kanban": true}'::jsonb ELSE b.view_props END,
    'project_details', (SELECT jsonb_build_object('id', p.id, 'identifier', p.identifier, 'name', p.name, 'description', p.description,
                                                  'cover_image', NULL, 'logo_props', p.logo_props) FROM projects p WHERE p.id = b.project_id),
    'workspace_detail', (SELECT jsonb_build_object('id', w.id, 'name', w.name, 'slug', w.slug) FROM workspaces w WHERE w.id = b.workspace_id)
  )
$$;
