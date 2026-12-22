-- `default_state` is the id its first state gets in states-default, in the same transaction.
INSERT INTO projects AS p (id, workspace_id, identifier, name, description, network, project_lead, default_state, created_by)
SELECT gen_random_uuid(), :workspace::uuid, identifier, COALESCE(NULLIF(body ->> 'name', ''), identifier), COALESCE(body ->> 'description', ''),
  COALESCE((body ->> 'network')::int, 2), COALESCE(NULLIF(body ->> 'project_lead', '')::uuid, :user::uuid), gen_random_uuid(), :user::uuid
FROM (SELECT :body::jsonb AS body, upper(btrim(:body::jsonb ->> 'identifier')) AS identifier) new
RETURNING p.id, project_answer(p, 20) AS project
