-- The pages under one that goes away, or to another project, stay at the top.
UPDATE pages SET parent_id = NULL WHERE parent_id::text = lower(:page)
