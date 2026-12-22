-- Covers of people and projects, which had no column, and their images in what the web app reads.
-- An image is the address it is shown from: `/api/assets/v2/static/<id>/` for an uploaded one.
ALTER TABLE users ADD COLUMN cover_image TEXT;
ALTER TABLE projects ADD COLUMN cover_image TEXT;

CREATE OR REPLACE FUNCTION user_answer(u users) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', u.id, 'email', u.email, 'username', u.username, 'first_name', u.first_name, 'last_name', u.last_name,
    'display_name', COALESCE(NULLIF(u.display_name, ''), split_part(u.email, '@', 1)),
    'avatar', u.avatar, 'avatar_url', NULLIF(u.avatar, ''), 'cover_image', u.cover_image, 'cover_image_url', u.cover_image,
    'is_active', u.is_active, 'is_bot', u.is_bot, 'is_email_verified', u.is_email_verified, 'is_password_autoset', FALSE,
    'user_timezone', u.user_timezone, 'date_joined', plane_time(u.date_joined),
    'last_login_medium', u.last_login_medium, 'last_login_time', plane_time(u.last_login_time)
  )
$$;

CREATE OR REPLACE FUNCTION project_answer(p projects, member_role INT) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object(
    'id', p.id, 'name', p.name, 'identifier', p.identifier, 'description', p.description, 'workspace', p.workspace_id,
    'network', p.network, 'sort_order', p.sort_order, 'logo_props', p.logo_props, 'cover_image', p.cover_image, 'cover_image_url', p.cover_image,
    'cycle_view', p.cycle_view, 'module_view', p.module_view, 'issue_views_view', p.issue_views_view,
    'page_view', p.page_view, 'inbox_view', p.inbox_view, 'guest_view_all_features', FALSE,
    'member_role', member_role, 'is_favorite', FALSE, 'project_lead', p.project_lead, 'default_state', p.default_state,
    'estimate', p.estimate_id, 'next_work_item_sequence', p.next_sequence_id,
    'anchor', (SELECT b.anchor FROM deploy_boards b WHERE b.project_id = p.id), -- set while published to /spaces
    'intake_count', (SELECT COUNT(*) FROM intake_issues i WHERE i.project_id = p.id AND i.status = -2),
    'archived_at', plane_time(p.archived_at), 'created_at', plane_time(p.created_at), 'updated_at', plane_time(p.updated_at),
    'created_by', p.created_by, 'updated_by', p.created_by
  )
$$;

-- The image an edit names in `field`: an empty one removes it, and an address that is neither the web's nor
-- an uploaded image's changes nothing, like a field left out.
CREATE FUNCTION edited_image(body JSONB, field TEXT, current TEXT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN NOT body ? field THEN current
    WHEN COALESCE(body ->> field, '') = '' THEN NULL
    WHEN body ->> field ~ '^(https?://|/api/assets/v2/static/)' THEN body ->> field
    ELSE current END
$$;

-- Where an uploaded avatar, cover or logo is shown from.
CREATE FUNCTION image_address(asset UUID) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT '/api/assets/v2/static/' || asset || '/'
$$;

-- What a member of a file's workspace may do to it: a logo is for an admin, a person's image for them, a
-- work item's attachment for who sent it or an admin, and the rest for any member.
CREATE FUNCTION may_change_asset(a file_assets, actor UUID, member_role INT) RETURNS BOOLEAN LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN a.entity_type = 'WORKSPACE_LOGO' THEN member_role >= 20
    WHEN a.entity_type IN ('USER_AVATAR', 'USER_COVER') THEN a.user_id IS NOT DISTINCT FROM actor
    WHEN a.entity_type = 'ISSUE_ATTACHMENT' THEN member_role >= 20 OR a.user_id IS NOT DISTINCT FROM actor
    ELSE TRUE END
$$;
