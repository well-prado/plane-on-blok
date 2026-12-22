-- Before modules/members-add, when the edit names the members (`member_ids`).
DELETE FROM module_members x WHERE x.module_id = :module::uuid AND jsonb_typeof(:body::jsonb -> 'member_ids') = 'array'
