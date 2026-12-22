-- A personal access token (/api/users/api-tokens) belongs to its user, not to a workspace.
ALTER TABLE api_tokens ALTER COLUMN workspace_id DROP NOT NULL;
