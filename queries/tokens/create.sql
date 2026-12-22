INSERT INTO api_tokens AS t (id, workspace_id, user_id, label, description, token, expired_at)
VALUES (:id::uuid, :workspace::uuid, :user::uuid, COALESCE(NULLIF(btrim(:label::text), ''), 'API Token'), COALESCE(:description::text, ''),
  :token, to_timestamp(:expires::bigint))
RETURNING row_answer(to_jsonb(t)) || jsonb_build_object('user', t.user_id) AS token
