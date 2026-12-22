DELETE FROM issues WHERE id::text = lower(:draft) AND workspace_id = :workspace::uuid AND is_draft
