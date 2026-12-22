-- Whether a points estimate would keep a value that is no number.
SELECT EXISTS (SELECT 1 FROM estimate_points p JOIN estimates e ON e.id = p.estimate_id WHERE e.id = :estimate::uuid AND e.type = 'points' AND NOT is_points(p.value)) AS found
