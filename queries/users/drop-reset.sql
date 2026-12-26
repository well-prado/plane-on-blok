-- A link for a new password went to the address the account had.
DELETE FROM password_resets WHERE user_id = :user::uuid
