-- The points after a deleted one move up.
UPDATE estimate_points p SET key = p.key - 1, updated_at = NOW() WHERE p.estimate_id::text = lower(:estimate) AND p.key > :key::int
