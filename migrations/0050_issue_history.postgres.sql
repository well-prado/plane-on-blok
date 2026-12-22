-- The versions of a description and who follows a work item are kept by the tables themselves, so
-- every route that writes one (web, API, intake, live editing) keeps them the same way.

-- When the editor last put the description in its own form; an update of that moment is nobody's edit.
ALTER TABLE issues ADD COLUMN rewritten_at TIMESTAMPTZ;
CREATE TABLE issue_description_versions (
  id UUID PRIMARY KEY, issue_id UUID NOT NULL REFERENCES issues(id) ON DELETE CASCADE, project_id UUID NOT NULL, workspace_id UUID NOT NULL,
  description_html TEXT NOT NULL, owned_by UUID, last_saved_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX issue_description_versions_issue ON issue_description_versions (issue_id, last_saved_at DESC);

-- What one person writes within ten minutes is one version.
CREATE FUNCTION keep_description_version() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE last issue_description_versions; author UUID := COALESCE(NEW.updated_by, NEW.created_by);
BEGIN
  IF NEW.is_draft OR NEW.rewritten_at = NOW() OR (TG_OP = 'UPDATE' AND NEW.description_html = OLD.description_html) OR (TG_OP = 'INSERT' AND NEW.description_html IN ('', '<p></p>')) THEN RETURN NULL; END IF;
  SELECT * INTO last FROM issue_description_versions v WHERE v.issue_id = NEW.id ORDER BY v.last_saved_at DESC LIMIT 1;
  IF last.owned_by = author AND last.last_saved_at > NOW() - INTERVAL '10 minutes' THEN
    UPDATE issue_description_versions SET description_html = NEW.description_html, last_saved_at = NOW() WHERE id = last.id;
  ELSE
    IF last.id IS NULL AND TG_OP = 'UPDATE' AND OLD.description_html NOT IN ('', '<p></p>') THEN
      INSERT INTO issue_description_versions (id, issue_id, project_id, workspace_id, description_html, owned_by, last_saved_at)
      VALUES (gen_random_uuid(), NEW.id, NEW.project_id, NEW.workspace_id, OLD.description_html, COALESCE(OLD.updated_by, OLD.created_by), OLD.updated_at);
    END IF;
    INSERT INTO issue_description_versions (id, issue_id, project_id, workspace_id, description_html, owned_by)
    VALUES (gen_random_uuid(), NEW.id, NEW.project_id, NEW.workspace_id, NEW.description_html, author);
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER keep_description_version AFTER INSERT OR UPDATE OF description_html ON issues FOR EACH ROW EXECUTE FUNCTION keep_description_version();

-- Who creates, changes, comments or is assigned to a work item follows it.
CREATE FUNCTION follow_issue() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO issue_subscribers (issue_id, user_id) SELECT NEW.issue_id, u.id FROM users u
  WHERE u.id = (CASE WHEN TG_TABLE_NAME = 'issue_assignees' THEN to_jsonb(NEW) ->> 'user_id' ELSE to_jsonb(NEW) ->> 'actor_id' END)::uuid
  ON CONFLICT DO NOTHING;
  RETURN NULL;
END $$;
CREATE TRIGGER follow_when_assigned AFTER INSERT ON issue_assignees FOR EACH ROW EXECUTE FUNCTION follow_issue();
CREATE TRIGGER follow_when_acting AFTER INSERT ON issue_activities FOR EACH ROW EXECUTE FUNCTION follow_issue();
CREATE TRIGGER follow_when_commenting AFTER INSERT ON issue_comments FOR EACH ROW EXECUTE FUNCTION follow_issue();
INSERT INTO issue_subscribers (issue_id, user_id)
SELECT i.id, i.created_by FROM issues i JOIN users u ON u.id = i.created_by WHERE NOT i.is_draft UNION SELECT a.issue_id, a.user_id FROM issue_assignees a
ON CONFLICT DO NOTHING;

CREATE FUNCTION point_id(point TEXT) RETURNS UUID LANGUAGE sql STABLE AS $$
  SELECT e.id FROM estimate_points e WHERE e.id::text = point
$$;
CREATE FUNCTION estimate_value(point TEXT) RETURNS TEXT LANGUAGE sql STABLE AS $$
  SELECT COALESCE((SELECT e.value FROM estimate_points e WHERE e.id::text = point), point)
$$;

-- What changes in a work item is a line of its history per field, whoever wrote it (`updated_by`). With
-- nobody there, it was Plane itself, on its daily round. A line is read by `field`, `old_value` and
-- `new_value`, with the ids of what they name in `old_identifier` and `new_identifier`.
CREATE FUNCTION log_issue_change() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE alone BOOLEAN := NEW.updated_by IS NULL; actor UUID := NEW.updated_by; last issue_activities;
BEGIN
  IF NEW.is_draft THEN RETURN NULL; END IF;
  IF TG_OP = 'INSERT' OR OLD.is_draft THEN
    INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, new_value, comment, created_at)
    SELECT gen_random_uuid(), NEW.id, NEW.project_id, NEW.workspace_id, NEW.created_by, 'created', 'issue', NEW.name, 'created the issue', clock_timestamp()
    WHERE NEW.created_by IS NOT NULL;
    RETURN NULL;
  END IF;
  IF alone THEN SELECT p.created_by INTO actor FROM projects p WHERE p.id = NEW.project_id; END IF;
  IF actor IS NULL THEN RETURN NULL; END IF;
  INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, old_identifier, new_identifier, comment, created_at)
  SELECT gen_random_uuid(), NEW.id, NEW.project_id, NEW.workspace_id, actor, line.verb, line.field, line.was, line.becomes, line.old_id, line.new_id, line.comment, clock_timestamp()
  FROM (
    SELECT 'updated' AS verb, 'name' AS field, OLD.name AS was, NEW.name AS becomes, NULL::uuid AS old_id, NULL::uuid AS new_id, 'updated the name to' AS comment WHERE NEW.name <> OLD.name
    UNION ALL SELECT 'updated', 'state', CASE WHEN NOT alone THEN was.name END, becomes.name, was.id, becomes.id, CASE WHEN alone THEN 'Plane updated the state to ' ELSE 'updated the state to' END
      FROM states was, states becomes WHERE was.id = OLD.state_id AND becomes.id = NEW.state_id AND NEW.state_id <> OLD.state_id
    UNION ALL SELECT 'updated', 'priority', OLD.priority, NEW.priority, NULL, NULL, 'updated the priority to' WHERE NEW.priority <> OLD.priority
    UNION ALL SELECT 'updated', 'parent', COALESCE(issue_key(OLD.parent_id), ''), COALESCE(issue_key(NEW.parent_id), ''), OLD.parent_id, NEW.parent_id, 'updated the parent issue to'
      WHERE NEW.parent_id IS DISTINCT FROM OLD.parent_id
    UNION ALL SELECT 'updated', 'start_date', COALESCE(OLD.start_date, ''), COALESCE(NEW.start_date, ''), NULL, NULL, 'updated the start date to '
      WHERE COALESCE(NEW.start_date, '') <> COALESCE(OLD.start_date, '')
    UNION ALL SELECT 'updated', 'target_date', COALESCE(OLD.target_date, ''), COALESCE(NEW.target_date, ''), NULL, NULL, 'updated the target date to'
      WHERE COALESCE(NEW.target_date, '') <> COALESCE(OLD.target_date, '')
    UNION ALL SELECT CASE WHEN NEW.estimate_point IS NULL THEN 'removed' ELSE 'updated' END, 'estimate_' || COALESCE((SELECT e.type FROM projects p JOIN estimates e ON e.id = p.estimate_id WHERE p.id = NEW.project_id), 'points'),
      estimate_value(OLD.estimate_point), estimate_value(NEW.estimate_point), point_id(OLD.estimate_point), point_id(NEW.estimate_point), 'updated the estimate point to ' WHERE NEW.estimate_point IS DISTINCT FROM OLD.estimate_point
    UNION ALL SELECT 'updated', 'archived_at', CASE WHEN NEW.archived_at IS NULL THEN 'archive' END, CASE WHEN NEW.archived_at IS NULL THEN 'restore' WHEN alone THEN 'archive' ELSE 'manual_archive' END, NULL, NULL,
      CASE WHEN NEW.archived_at IS NULL THEN 'has restored the issue' WHEN alone THEN 'Plane has archived the issue' ELSE 'Actor has archived the issue' END
      WHERE (NEW.archived_at IS NULL) <> (OLD.archived_at IS NULL)
  ) line;
  -- Someone who keeps writing a description makes one line, moved to the last time they did.
  IF NEW.description_html <> OLD.description_html AND NEW.rewritten_at IS DISTINCT FROM NOW() THEN
    SELECT * INTO last FROM issue_activities a WHERE a.issue_id = NEW.id ORDER BY a.created_at DESC LIMIT 1;
    IF last.field = 'description' AND last.actor_id = actor THEN UPDATE issue_activities SET created_at = clock_timestamp() WHERE id = last.id;
    ELSE
      INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, comment, created_at)
      VALUES (gen_random_uuid(), NEW.id, NEW.project_id, NEW.workspace_id, actor, 'updated', 'description', OLD.description_html, NEW.description_html, 'updated the description to', clock_timestamp());
    END IF;
  END IF;
  RETURN NULL;
END $$;
CREATE TRIGGER log_issue_change AFTER INSERT OR UPDATE ON issues FOR EACH ROW EXECUTE FUNCTION log_issue_change();

-- Who and what label came or left, in the transaction that edits their work item: one that is deleted,
-- or a label deleted from its project, leaves no line.
CREATE FUNCTION log_issue_list_change() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE item JSONB := CASE WHEN TG_OP = 'DELETE' THEN to_jsonb(OLD) ELSE to_jsonb(NEW) END; gone BOOLEAN := TG_OP = 'DELETE'; what TEXT; called TEXT; thing UUID := COALESCE(item ->> 'user_id', item ->> 'label_id')::uuid;
BEGIN
  IF TG_TABLE_NAME = 'issue_labels' THEN what := 'label'; SELECT l.name INTO called FROM labels l WHERE l.id = thing;
  ELSE what := 'assignee'; SELECT u.display_name INTO called FROM users u WHERE u.id = thing; END IF;
  INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, old_identifier, new_identifier, comment, created_at)
  SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, i.updated_by, 'updated', what || 's', CASE WHEN gone THEN called ELSE '' END, CASE WHEN gone THEN '' ELSE called END,
    CASE WHEN gone THEN thing END, CASE WHEN NOT gone THEN thing END, CASE WHEN gone THEN 'removed ' ELSE 'added ' END || what || ' ', clock_timestamp()
  FROM issues i WHERE i.id = (item ->> 'issue_id')::uuid AND i.updated_at = NOW() AND i.updated_by IS NOT NULL AND NOT i.is_draft AND called IS NOT NULL
    AND (what = 'assignee' OR i.created_at < NOW());
  RETURN NULL;
END $$;
CREATE TRIGGER log_assignees AFTER INSERT OR DELETE ON issue_assignees FOR EACH ROW EXECUTE FUNCTION log_issue_list_change();
CREATE TRIGGER log_labels AFTER INSERT OR DELETE ON issue_labels FOR EACH ROW EXECUTE FUNCTION log_issue_list_change();

-- A new link, file or relation is a line in the history of its work item (of both, for a relation).
CREATE FUNCTION issue_key(issue UUID) RETURNS TEXT LANGUAGE sql STABLE AS $$
  SELECT p.identifier || '-' || i.sequence_id FROM issues i JOIN projects p ON p.id = i.project_id WHERE i.id = issue
$$;
CREATE FUNCTION log_addition() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE added JSONB := to_jsonb(NEW); actor UUID := COALESCE(added ->> 'created_by', added ->> 'uploaded_by')::uuid;
BEGIN
  IF actor IS NULL THEN RETURN NULL; END IF;
  INSERT INTO issue_activities (id, issue_id, project_id, workspace_id, actor_id, verb, field, old_value, new_value, old_identifier, new_identifier, comment)
  SELECT gen_random_uuid(), i.id, i.project_id, i.workspace_id, actor, line.verb, line.field, line.was, line.becomes, line.old_id, line.new_id, line.comment
  FROM (
    SELECT NEW.issue_id AS issue, 'created' AS verb, 'link' AS field, NULL AS was, added ->> 'url' AS becomes, NULL::uuid AS old_id, NEW.id AS new_id, 'created a link' AS comment WHERE TG_TABLE_NAME = 'issue_links'
    UNION ALL SELECT NEW.issue_id, 'created', 'attachment', NULL, added ->> 'filename', NULL, NEW.id, 'created an attachment' WHERE TG_TABLE_NAME = 'issue_attachments'
    UNION ALL SELECT NEW.issue_id, 'updated', added ->> 'relation_type', '', issue_key((added ->> 'related_issue_id')::uuid), (added ->> 'related_issue_id')::uuid, NULL,
      'added ' || (added ->> 'relation_type') || ' relation' WHERE TG_TABLE_NAME = 'issue_relations'
    UNION ALL SELECT (added ->> 'related_issue_id')::uuid, 'updated', other_side(added ->> 'relation_type'), '', issue_key(NEW.issue_id), NEW.issue_id, NULL,
      'added ' || other_side(added ->> 'relation_type') || ' relation' WHERE TG_TABLE_NAME = 'issue_relations'
  ) line JOIN issues i ON i.id = line.issue;
  RETURN NULL;
END $$;
CREATE TRIGGER log_new_link AFTER INSERT ON issue_links FOR EACH ROW EXECUTE FUNCTION log_addition();
CREATE TRIGGER log_new_attachment AFTER INSERT ON issue_attachments FOR EACH ROW EXECUTE FUNCTION log_addition();
CREATE TRIGGER log_new_relation AFTER INSERT ON issue_relations FOR EACH ROW EXECUTE FUNCTION log_addition();

CREATE FUNCTION intake_status(status INT) RETURNS TEXT LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE status WHEN -2 THEN 'Pending' WHEN -1 THEN 'Rejected' WHEN 0 THEN 'Snoozed' WHEN 1 THEN 'Accepted' WHEN 2 THEN 'Duplicate' END
$$;
