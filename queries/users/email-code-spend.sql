DELETE FROM email_changes WHERE user_id = :user::uuid AND code_hash = :hash
