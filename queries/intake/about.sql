-- A project has one intake, known by the project's own id.
SELECT jsonb_build_object('id', p.id, 'name', p.name || ' Intake', 'description', '', 'is_default', TRUE, 'view_props', '{}'::jsonb, 'logo_props', '{}'::jsonb, 'project', p.id, 'workspace', p.workspace_id,
  'project_detail', jsonb_build_object('id', p.id, 'identifier', p.identifier, 'name', p.name, 'description', p.description, 'logo_props', p.logo_props, 'cover_image', p.cover_image, 'cover_image_url', p.cover_image),
  'pending_issue_count', (SELECT COUNT(*) FROM intake_issues n WHERE n.project_id = p.id AND n.status = -2)) AS intake
FROM projects p WHERE p.id = :project::uuid
