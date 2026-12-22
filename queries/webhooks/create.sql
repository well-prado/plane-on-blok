INSERT INTO webhooks AS w (id, created_by, workspace_id, url, secret_key, is_active, project, issue, module, cycle, issue_comment)
SELECT gen_random_uuid(), :user::uuid, :workspace::uuid, body ->> 'url', 'plane_wh_' || replace(gen_random_uuid()::text || gen_random_uuid()::text, '-', ''),
  COALESCE((body ->> 'is_active')::boolean, TRUE), COALESCE((body ->> 'project')::boolean, TRUE), COALESCE((body ->> 'issue')::boolean, TRUE),
  COALESCE((body ->> 'module')::boolean, TRUE), COALESCE((body ->> 'cycle')::boolean, TRUE), COALESCE((body ->> 'issue_comment')::boolean, TRUE)
FROM (SELECT :body::jsonb AS body) new
RETURNING webhook_answer(w) AS webhook
