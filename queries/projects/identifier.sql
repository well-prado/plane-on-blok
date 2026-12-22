-- Whether another project of the workspace already uses an identifier (`project` is the one being edited).
SELECT found.taken AS exists, CASE WHEN found.taken THEN jsonb_build_array(found.identifier) ELSE '[]'::jsonb END AS identifiers
FROM (
  SELECT asked.identifier, EXISTS (
    SELECT 1 FROM projects p WHERE p.workspace_id = :workspace::uuid AND p.identifier = asked.identifier AND p.id::text IS DISTINCT FROM :project::text
  ) AS taken
  FROM (SELECT upper(btrim(:identifier::text)) AS identifier) asked
) found
