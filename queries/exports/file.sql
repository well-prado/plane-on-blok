SELECT e.csv_content AS csv FROM exporter_history e WHERE e.id::text = lower(:export) AND e.workspace_id = :workspace::uuid
