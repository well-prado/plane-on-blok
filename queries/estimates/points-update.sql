-- The points an edit names by id take its key and value.
UPDATE estimate_points p SET key = COALESCE((new.point ->> 'key')::int, p.key), value = COALESCE(new.point ->> 'value', p.value), updated_by = :user::uuid, updated_at = NOW()
FROM jsonb_array_elements(:body::jsonb -> 'estimate_points') new (point)
WHERE p.estimate_id = :estimate::uuid AND p.id::text = lower(new.point ->> 'id')
