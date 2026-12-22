-- A draft becomes a work item now, on top of its column.
UPDATE issues i SET is_draft = FALSE, created_at = NOW(), updated_at = NOW(), updated_by = :user::uuid, sort_order = COALESCE((SELECT MIN(x.sort_order) - 10000 FROM issues x WHERE x.state_id = i.state_id AND NOT x.is_draft), 65535)
WHERE i.id = :draft::uuid AND i.is_draft
RETURNING i.id, i.project_id
