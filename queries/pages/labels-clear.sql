-- Before pages/labels-add, when the edit names the labels.
DELETE FROM page_labels x WHERE x.page_id = :page::uuid AND jsonb_typeof(:body::jsonb -> 'labels') = 'array'
