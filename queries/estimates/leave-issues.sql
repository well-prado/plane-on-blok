-- Work items lose the points of an estimate that is about to go: one `point` of it (for `instead`, another of its points, or none), or all.
UPDATE issues i SET estimate_point = (SELECT x.id::text FROM estimate_points x WHERE x.id::text = lower(:instead::text) AND x.estimate_id::text = lower(:estimate) AND x.id <> p.id), updated_at = NOW()
FROM estimate_points p JOIN estimates e ON e.id = p.estimate_id
WHERE i.estimate_point = p.id::text AND i.project_id = e.project_id AND e.id::text = lower(:estimate) AND e.project_id = :project::uuid
  AND (:point::text IS NULL OR p.id::text = lower(:point))
