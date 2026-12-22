-- Takes the project's next work item number. Run it in the transaction that writes the work item.
UPDATE projects SET next_sequence_id = next_sequence_id + 1
WHERE id = :project::uuid
RETURNING next_sequence_id - 1 AS number
