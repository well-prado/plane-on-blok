-- A work item's file, and whether this person may delete it: whoever sent it, or an admin (role 20).
SELECT a.id, COALESCE(a.uploaded_by = :user::uuid, FALSE) OR :role::int >= 20 AS allowed
FROM issue_attachments a
WHERE a.id::text = lower(:attachment) AND a.issue_id::text = lower(:issue) AND a.project_id = :project::uuid
