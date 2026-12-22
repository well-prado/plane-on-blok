-- The lists of work items filter, group and order as Plane does: the filters the web app
-- builds (`filters`, a tree of and/or/not over fields) and the older ones of the address (`state=..`,
-- `labels=..`, `target_date=2026-01-01;after`) become one tree, checked one work item at a time.
ALTER TABLE projects ADD COLUMN guest_view_all_features BOOLEAN NOT NULL DEFAULT FALSE;
CREATE INDEX issue_assignees_user ON issue_assignees (user_id);
CREATE INDEX cycle_issues_issue ON cycle_issues (issue_id);
CREATE INDEX module_issues_issue ON module_issues (issue_id);
CREATE INDEX issues_parent ON issues (parent_id) WHERE parent_id IS NOT NULL;

-- A date of the address, "2026-01-01;after", "2_weeks;before;fromnow" or a day alone, as a condition.
CREATE FUNCTION issue_date_condition(field TEXT, asked TEXT) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT CASE
    WHEN split_part(asked, ';', 1) ~ '^\d{1,4}_(weeks|months)$' THEN jsonb_build_object(
      field || CASE WHEN split_part(asked, ';', 2) = 'after' THEN '__gte' ELSE '__lte' END,
      (CURRENT_DATE + CASE WHEN split_part(asked, ';', 3) = 'fromnow' THEN 1 ELSE -1 END
        * split_part(asked, '_', 1)::int * CASE WHEN asked LIKE '%\_months%' THEN 30 ELSE 7 END)::text)
    WHEN asked LIKE '%;after%' THEN jsonb_build_object(field || '__gte', split_part(asked, ';', 1))
    WHEN asked LIKE '%;%' THEN jsonb_build_object(field || '__lte', split_part(asked, ';', 1))
    ELSE jsonb_build_object(field || '__exact', asked) END
$$;

-- What the address of a list asks for, as one tree of filters; NULL when it asks for nothing.
CREATE FUNCTION issue_filter_tree(query JSONB) RETURNS JSONB LANGUAGE plpgsql STABLE AS $$
DECLARE parts JSONB := '[]'; tree JSONB; named RECORD; asked TEXT[]; one TEXT;
BEGIN
  IF COALESCE(query ->> 'filters', '') <> '' THEN
    BEGIN tree := (query ->> 'filters')::jsonb;
    EXCEPTION WHEN OTHERS THEN tree := '{"unreadable__exact": ""}'; END;
    IF tree <> '{}' THEN parts := parts || jsonb_build_array(tree); END IF;
  END IF;
  FOR named IN SELECT * FROM (VALUES ('state', 'state_id'), ('state_group', 'state_group'), ('priority', 'priority'), ('estimate_point', 'estimate_point'),
    ('parent', 'parent_id'), ('labels', 'label_id'), ('assignees', 'assignee_id'), ('mentions', 'mention_id'), ('created_by', 'created_by_id'),
    ('project', 'project_id'), ('cycle', 'cycle_id'), ('module', 'module_id'), ('subscriber', 'subscriber_id')) v (param, field)
  LOOP
    asked := array_remove(array_remove(regexp_split_to_array(btrim(COALESCE(query ->> named.param, '')), '\s*,\s*'), ''), 'null');
    CONTINUE WHEN cardinality(asked) = 0;
    IF 'None' = ANY (asked) AND named.param <> 'priority' THEN
      parts := parts || jsonb_build_array(jsonb_build_object('or', jsonb_build_array(
        jsonb_build_object(named.field || '__isnull', 'true'), jsonb_build_object(named.field || '__in', to_jsonb(array_remove(asked, 'None'))))));
    ELSE parts := parts || jsonb_build_array(jsonb_build_object(named.field || '__in', to_jsonb(asked)));
    END IF;
  END LOOP;
  FOR named IN SELECT v.field, query ->> v.field AS value FROM unnest(ARRAY['created_at', 'updated_at', 'completed_at', 'start_date', 'target_date']) v (field)
  LOOP
    FOREACH one IN ARRAY array_remove(regexp_split_to_array(btrim(COALESCE(named.value, '')), '\s*,\s*'), '') LOOP
      parts := parts || jsonb_build_array(CASE WHEN one = 'None' THEN jsonb_build_object(named.field || '__isnull', 'true') ELSE issue_date_condition(named.field, one) END);
    END LOOP;
  END LOOP;
  IF COALESCE(query ->> 'updated_at__gt', '') <> '' THEN parts := parts || jsonb_build_array(jsonb_build_object('updated_at__gt', query ->> 'updated_at__gt')); END IF;
  IF COALESCE(query ->> 'name', '') <> '' THEN parts := parts || jsonb_build_array(jsonb_build_object('name__icontains', query ->> 'name')); END IF;
  IF query ->> 'sub_issue' = 'false' THEN parts := parts || '[{"parent_id__isnull": "true"}]'; END IF;
  IF query ->> 'start_target_date' = 'true' THEN parts := parts || '[{"start_date__isnull": "false"}, {"target_date__isnull": "false"}]'; END IF;
  IF query ->> 'type' = 'backlog' THEN parts := parts || '[{"state_group__in": ["backlog"]}]';
  ELSIF query ->> 'type' = 'active' THEN parts := parts || '[{"state_group__in": ["unstarted", "started"]}]'; END IF;
  RETURN CASE WHEN jsonb_array_length(parts) > 0 THEN jsonb_build_object('and', parts) END;
END $$;

-- Whether a work item passes one condition, such as "label_id__in". `zone` is where the caller's days
-- begin. A condition Plane does not know is passed by none.
CREATE FUNCTION issue_passes_one(i issues, condition TEXT, asked JSONB, zone TEXT) RETURNS BOOLEAN LANGUAGE plpgsql STABLE AS $$
DECLARE
  field TEXT := regexp_replace(condition, '__(exact|in|range|isnull|gte|lte|gt|icontains)$', '');
  op TEXT := COALESCE(substring(condition FROM '__(exact|in|range|isnull|gte|lte|gt|icontains)$'), 'exact');
  wanted TEXT[] := CASE WHEN jsonb_typeof(asked) = 'array' THEN ARRAY(SELECT jsonb_array_elements_text(asked))
    WHEN op IN ('in', 'range') THEN regexp_split_to_array(COALESCE(asked #>> '{}', ''), '\s*,\s*') ELSE ARRAY[asked #>> '{}'] END;
  has TEXT[]; day TEXT;
BEGIN
  IF condition = 'updated_at__gt' THEN RETURN i.updated_at > wanted[1]::timestamptz; END IF;
  IF field IN ('start_date', 'target_date', 'created_at', 'updated_at', 'completed_at') THEN
    day := CASE field WHEN 'start_date' THEN left(i.start_date, 10) WHEN 'target_date' THEN left(i.target_date, 10)
      WHEN 'created_at' THEN (i.created_at AT TIME ZONE zone)::date::text WHEN 'updated_at' THEN (i.updated_at AT TIME ZONE zone)::date::text
      ELSE (i.completed_at AT TIME ZONE zone)::date::text END;
    RETURN CASE op WHEN 'isnull' THEN (NULLIF(day, '') IS NULL) = (wanted[1] = 'true') WHEN 'gte' THEN COALESCE(day >= left(wanted[1], 10), FALSE)
      WHEN 'lte' THEN COALESCE(day <= left(wanted[1], 10), FALSE) WHEN 'range' THEN COALESCE(day BETWEEN left(wanted[1], 10) AND left(wanted[2], 10), FALSE)
      ELSE COALESCE(day = ANY (SELECT left(w, 10) FROM unnest(wanted) w), FALSE) END;
  END IF;
  has := CASE field
    WHEN 'state_id' THEN ARRAY[i.state_id::text]
    WHEN 'state_group' THEN ARRAY(SELECT s.state_group FROM states s WHERE s.id = i.state_id)
    WHEN 'priority' THEN ARRAY[COALESCE(NULLIF(i.priority, ''), 'none')]
    WHEN 'estimate_point' THEN array_remove(ARRAY[NULLIF(i.estimate_point, '')], NULL)
    WHEN 'parent_id' THEN array_remove(ARRAY[i.parent_id::text], NULL)
    WHEN 'project_id' THEN ARRAY[i.project_id::text]
    WHEN 'created_by_id' THEN array_remove(ARRAY[i.created_by::text], NULL)
    WHEN 'label_id' THEN ARRAY(SELECT x.label_id::text FROM issue_labels x WHERE x.issue_id = i.id)
    WHEN 'assignee_id' THEN ARRAY(SELECT x.user_id::text FROM issue_assignees x WHERE x.issue_id = i.id)
    WHEN 'subscriber_id' THEN ARRAY(SELECT x.user_id::text FROM issue_subscribers x WHERE x.issue_id = i.id)
    WHEN 'cycle_id' THEN ARRAY(SELECT x.cycle_id::text FROM cycle_issues x WHERE x.issue_id = i.id)
    WHEN 'module_id' THEN ARRAY(SELECT x.module_id::text FROM module_issues x WHERE x.issue_id = i.id)
    WHEN 'mention_id' THEN ARRAY(SELECT w FROM unnest(wanted) w WHERE length(w) = 36 AND (position('entity_identifier="' || lower(w) IN i.description_html) > 0
      OR EXISTS (SELECT 1 FROM issue_comments c WHERE c.issue_id = i.id AND position('entity_identifier="' || lower(w) IN c.comment_html) > 0)))
    WHEN 'is_draft' THEN ARRAY[i.is_draft::text]
    WHEN 'is_archived' THEN ARRAY[(i.archived_at IS NOT NULL)::text]
    WHEN 'name' THEN ARRAY[i.name] END;
  RETURN CASE WHEN has IS NULL THEN NULL WHEN op = 'isnull' THEN (cardinality(has) = 0) = (wanted[1] = 'true')
    WHEN op = 'icontains' THEN position(lower(wanted[1]) IN lower(has[1])) > 0
    ELSE EXISTS (SELECT 1 FROM unnest(wanted) w WHERE lower(w) = ANY (has)) END;
END $$;

-- Whether a work item passes a tree of filters. An unknown condition leaves NULL, also under a `not`.
CREATE FUNCTION issue_passes(i issues, tree JSONB, zone TEXT) RETURNS BOOLEAN LANGUAGE plpgsql STABLE AS $$
DECLARE node RECORD; part JSONB; one BOOLEAN; found BOOLEAN; known BOOLEAN := TRUE;
BEGIN
  FOR node IN SELECT lower(e.key) AS key, e.key AS name, e.value FROM jsonb_each(tree) e LOOP
    IF node.key = 'not' THEN one := NOT issue_passes(i, node.value, zone);
    ELSIF node.key = 'and' THEN
      one := TRUE;
      FOR part IN SELECT * FROM jsonb_array_elements(node.value) LOOP one := one AND issue_passes(i, part, zone); EXIT WHEN one = FALSE; END LOOP;
    ELSIF node.key = 'or' THEN
      found := FALSE;
      FOR part IN SELECT * FROM jsonb_array_elements(node.value) LOOP found := found OR issue_passes(i, part, zone); EXIT WHEN found; END LOOP;
      one := found;
    ELSE one := issue_passes_one(i, node.name, node.value, zone);
    END IF;
    IF one = FALSE THEN RETURN FALSE; END IF;
    known := known AND one;
  END LOOP;
  RETURN known;
END $$;

-- The columns of a board a work item stands in: one, or one per label, person or module it has.
CREATE FUNCTION issue_columns(i issues, grouped TEXT) RETURNS SETOF TEXT LANGUAGE sql STABLE AS $$
  SELECT CASE grouped WHEN 'state_id' THEN i.state_id::text WHEN 'priority' THEN COALESCE(NULLIF(i.priority, ''), 'none') WHEN 'project_id' THEN i.project_id::text
    WHEN 'state__group' THEN (SELECT s.state_group FROM states s WHERE s.id = i.state_id)
    WHEN 'cycle_id' THEN COALESCE((SELECT x.cycle_id::text FROM cycle_issues x WHERE x.issue_id = i.id LIMIT 1), 'None')
    WHEN 'created_by' THEN COALESCE(i.created_by::text, 'None') WHEN 'target_date' THEN COALESCE(left(NULLIF(i.target_date, ''), 10), 'None')
    WHEN 'start_date' THEN COALESCE(left(NULLIF(i.start_date, ''), 10), 'None') ELSE '' END
  WHERE grouped IS NULL OR grouped NOT IN ('labels__id', 'assignees__id', 'issue_module__module_id')
  UNION ALL SELECT COALESCE(x.label_id::text, 'None') FROM (SELECT 1) one LEFT JOIN issue_labels x ON x.issue_id = i.id WHERE grouped = 'labels__id'
  UNION ALL SELECT COALESCE(x.user_id::text, 'None') FROM (SELECT 1) one LEFT JOIN issue_assignees x ON x.issue_id = i.id WHERE grouped = 'assignees__id'
  UNION ALL SELECT COALESCE(x.module_id::text, 'None') FROM (SELECT 1) one LEFT JOIN module_issues x ON x.issue_id = i.id WHERE grouped = 'issue_module__module_id'
$$;

-- Every column a board over those projects shows, with work items or without.
CREATE FUNCTION board_columns(projects UUID[], grouped TEXT) RETURNS SETOF TEXT LANGUAGE sql STABLE AS $$
  SELECT s.id::text FROM states s WHERE grouped = 'state_id' AND s.project_id = ANY (projects) AND s.state_group <> 'triage'
  UNION ALL SELECT unnest(ARRAY['urgent', 'high', 'medium', 'low', 'none']) WHERE grouped = 'priority'
  UNION ALL SELECT unnest(ARRAY['backlog', 'unstarted', 'started', 'completed', 'cancelled']) WHERE grouped = 'state__group'
  UNION ALL SELECT p::text FROM unnest(projects) p WHERE grouped = 'project_id'
  UNION ALL SELECT l.id::text FROM labels l WHERE grouped = 'labels__id' AND l.project_id = ANY (projects)
  UNION ALL SELECT DISTINCT m.user_id::text FROM project_members m WHERE grouped = 'assignees__id' AND m.project_id = ANY (projects)
  UNION ALL SELECT c.id::text FROM cycles c WHERE grouped = 'cycle_id' AND c.project_id = ANY (projects) AND c.archived_at IS NULL
  UNION ALL SELECT m.id::text FROM modules m WHERE grouped = 'issue_module__module_id' AND m.project_id = ANY (projects) AND m.archived_at IS NULL
  UNION ALL SELECT 'None' WHERE grouped IN ('labels__id', 'assignees__id', 'cycle_id', 'issue_module__module_id')
$$;
