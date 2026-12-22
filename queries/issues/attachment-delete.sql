DELETE FROM issue_attachments a WHERE a.id::text = lower(:attachment) AND a.workspace_id = :workspace::uuid
