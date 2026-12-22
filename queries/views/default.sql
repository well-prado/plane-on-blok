-- The view settings of who saved none, beside the ids (`ids`, an object) the route answers with them.
SELECT :ids::jsonb || default_view_props() AS view
