-- One turned on again starts with a clean count of failures.
UPDATE webhooks w SET updated_at = NOW(), url = COALESCE(NULLIF(body ->> 'url', ''), w.url),
  is_active = COALESCE((body ->> 'is_active')::boolean, w.is_active), project = COALESCE((body ->> 'project')::boolean, w.project),
  issue = COALESCE((body ->> 'issue')::boolean, w.issue), module = COALESCE((body ->> 'module')::boolean, w.module),
  cycle = COALESCE((body ->> 'cycle')::boolean, w.cycle), issue_comment = COALESCE((body ->> 'issue_comment')::boolean, w.issue_comment)
FROM (SELECT :body::jsonb AS body) new
WHERE w.id::text = lower(:webhook) AND w.workspace_id = :workspace::uuid
RETURNING webhook_answer(w) - 'secret_key' AS webhook
