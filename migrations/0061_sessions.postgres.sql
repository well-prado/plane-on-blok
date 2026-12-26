-- The sessions opened by signing in, by the id (`jti`) of their token, so that a new password can end them. The ones
-- opened before this table have no id and last until they expire, a week at most. API tokens are in api_tokens.
CREATE TABLE user_sessions (
  id UUID PRIMARY KEY,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at TIMESTAMPTZ NOT NULL
);
CREATE INDEX user_sessions_of_user ON user_sessions (user_id);
