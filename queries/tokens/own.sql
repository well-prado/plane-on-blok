-- One token of the caller with its value, so that it can be revoked. `workspace`: only that workspace's.
SELECT t.id, t.token FROM api_tokens t
WHERE t.id::text = lower(:id) AND t.user_id = :user::uuid AND (:workspace::uuid IS NULL OR t.workspace_id = :workspace::uuid)
