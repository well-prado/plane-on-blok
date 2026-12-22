-- Signing in again opens the account, in no workspace: this Plane sends no email that could.
UPDATE users SET is_active = FALSE WHERE id = :user::uuid
