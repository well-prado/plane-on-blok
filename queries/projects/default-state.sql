UPDATE projects p SET default_state = s.id
FROM states s WHERE s.id::text = lower(:state) AND s.project_id = p.id AND p.id = :project::uuid
RETURNING s.id
