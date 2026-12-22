-- Who did a cycle's work, its labels and its burndown, by work items or by points (`type` points, where the project uses them).
SELECT CASE
  WHEN c.progress_snapshot <> '{}' THEN c.progress_snapshot -> kind.part
  ELSE work_distribution(cycle_items(c.id), CASE kind.part WHEN 'distribution' THEN 'issues' ELSE 'estimates' END, plane_day(c.start_date), plane_day(c.end_date))
END AS analytics
FROM cycles c, (SELECT CASE WHEN :type::text = 'points' AND uses_points(:project::uuid) THEN 'estimate_distribution' ELSE 'distribution' END AS part) kind
WHERE c.id::text = lower(:cycle) AND c.project_id = :project::uuid
