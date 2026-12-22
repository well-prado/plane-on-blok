-- Adds the points a body lists to an estimate; one with no `key` takes its place in the list.
INSERT INTO estimate_points (estimate_id, key, value, description, created_by, updated_by)
SELECT :estimate::uuid, COALESCE((p.point ->> 'key')::int, p.place), COALESCE(p.point ->> 'value', ''), COALESCE(p.point ->> 'description', ''), :user::uuid, :user::uuid
FROM (SELECT COALESCE(:body::jsonb -> 'estimate_points', :body::jsonb -> 'points') AS points) new,
  jsonb_array_elements(CASE jsonb_typeof(new.points) WHEN 'array' THEN new.points ELSE '[]' END) WITH ORDINALITY p (point, place)
