INSERT INTO workspaces (id, slug, name, owner_id, organization_size)
SELECT gen_random_uuid(), slug, COALESCE(NULLIF(body ->> 'name', ''), slug), :user::uuid, body ->> 'organization_size'
FROM (SELECT :body::jsonb AS body, lower(btrim(:body::jsonb ->> 'slug')) AS slug) new
RETURNING id
