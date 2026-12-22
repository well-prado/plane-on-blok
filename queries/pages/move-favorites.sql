UPDATE user_favorites SET project_id = :target::uuid WHERE entity_type = 'page' AND entity_identifier = :page::uuid
