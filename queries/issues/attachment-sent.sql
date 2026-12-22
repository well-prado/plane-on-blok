-- A work item's file whose bytes have arrived.
SELECT a.id FROM issue_attachments a
WHERE a.id::text = lower(:attachment) AND a.issue_id::text = lower(:issue) AND a.project_id = :project::uuid
