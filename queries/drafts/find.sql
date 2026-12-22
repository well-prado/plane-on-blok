-- A draft is only its author's.
SELECT i.id, i.project_id, draft_answer(i) AS draft FROM issues i WHERE i.id::text = lower(:draft) AND i.workspace_id = :workspace::uuid AND i.is_draft AND i.created_by = :user::uuid
