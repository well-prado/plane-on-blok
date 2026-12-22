-- Webhooks are delivered. Triggers queue one row per event and active webhook in the transaction that made
-- the event, so none is lost and none is sent for an edit that rolled back; workflows/v1/webhooks/deliver sends them.
ALTER TABLE webhooks ADD COLUMN created_by UUID REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE webhook_logs ADD COLUMN request_headers JSONB NOT NULL DEFAULT '{}'::jsonb, ADD COLUMN response_headers JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN response_body TEXT NOT NULL DEFAULT '', ADD COLUMN retry_count INTEGER NOT NULL DEFAULT 0;
CREATE INDEX webhook_logs_newest ON webhook_logs (webhook_id, created_at DESC);

CREATE FUNCTION webhook_answer(w webhooks) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(w)) || jsonb_build_object('workspace', w.workspace_id, 'is_internal', FALSE, 'version', 'v1', 'updated_by', NULL, 'deleted_at', NULL)
$$;

CREATE TABLE webhook_deliveries (
  id UUID PRIMARY KEY,
  webhook_id UUID NOT NULL REFERENCES webhooks(id) ON DELETE CASCADE,
  event TEXT NOT NULL,
  action TEXT NOT NULL,
  entity_id UUID NOT NULL,
  activity JSONB,
  -- Written when it is first sent, with the thing as it is then; every retry sends the same bytes.
  body TEXT,
  attempts INTEGER NOT NULL DEFAULT 0,
  due_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX webhook_deliveries_due ON webhook_deliveries (due_at);

-- HMAC-SHA256 (RFC 2104) as hex, with what Postgres has built in: pgcrypto is not on every server.
CREATE FUNCTION hmac_sha256_hex(message TEXT, secret TEXT) RETURNS TEXT LANGUAGE plpgsql IMMUTABLE AS $$
DECLARE
  key BYTEA := convert_to(secret, 'UTF8');
  inner_pad BYTEA := decode(repeat('36', 64), 'hex');
  outer_pad BYTEA := decode(repeat('5c', 64), 'hex');
BEGIN
  IF length(key) > 64 THEN key := sha256(key); END IF;
  FOR n IN 0 .. length(key) - 1 LOOP
    inner_pad := set_byte(inner_pad, n, get_byte(key, n) # 54);
    outer_pad := set_byte(outer_pad, n, get_byte(key, n) # 92);
  END LOOP;
  RETURN encode(sha256(outer_pad || sha256(inner_pad || convert_to(message, 'UTF8'))), 'hex');
END $$;

CREATE FUNCTION queue_webhooks(workspace UUID, event_name TEXT, verb TEXT, entity UUID, change JSONB) RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO webhook_deliveries (id, webhook_id, event, action, entity_id, activity)
  SELECT gen_random_uuid(), w.id, event_name, verb, entity, change FROM webhooks w
  WHERE w.workspace_id = workspace AND w.is_active AND EXISTS (SELECT 1 FROM workspaces x WHERE x.id = workspace)
    AND CASE event_name WHEN 'project' THEN w.project WHEN 'issue' THEN w.issue WHEN 'module' THEN w.module WHEN 'cycle' THEN w.cycle WHEN 'issue_comment' THEN w.issue_comment END
$$;

CREATE FUNCTION webhook_change(field TEXT, old_value JSONB, new_value JSONB, actor UUID, old_identifier UUID, new_identifier UUID) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('field', field, 'old_value', old_value, 'new_value', new_value, 'old_identifier', old_identifier, 'new_identifier', new_identifier,
    'actor', (SELECT person_brief(u) || jsonb_build_object('email', u.email) FROM users u WHERE u.id = actor))
$$;

CREATE FUNCTION hook_activity() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE shown JSONB;
BEGIN
  IF NEW.field = 'comment' OR EXISTS (SELECT 1 FROM issues i WHERE i.id = NEW.issue_id AND i.is_draft) THEN RETURN NULL; END IF;
  shown := activity_answer(NEW);
  PERFORM queue_webhooks(NEW.workspace_id, 'issue', NEW.verb, NEW.issue_id, webhook_change(CASE WHEN NEW.verb = 'created' AND NEW.field = 'issue' THEN NULL ELSE NEW.field END,
    shown -> 'old_value', shown -> 'new_value', NEW.actor_id, COALESCE(NEW.old_identifier, (shown ->> 'old_identifier')::uuid), COALESCE(NEW.new_identifier, (shown ->> 'new_identifier')::uuid)));
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN RAISE WARNING 'no webhook of activity %: %', NEW.id, SQLERRM; RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER hook_activity AFTER INSERT ON issue_activities DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION hook_activity();

-- Projects, cycles, modules, comments, and items that go: TG_ARGV[0] is the event. An edit is one event per field that
-- changed; the ones that move on their own (order, counters, times) are none. What goes along with its project is none either.
CREATE FUNCTION hook_row() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  event TEXT := TG_ARGV[0];
  was JSONB := CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END;
  becomes JSONB := CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END;
  subject JSONB := COALESCE(becomes, was);
  part RECORD;
BEGIN
  IF event <> 'project' AND NOT EXISTS (SELECT 1 FROM projects p WHERE p.id::text = subject ->> 'project_id') THEN RETURN NULL; END IF;
  IF event = 'issue_comment' AND NOT EXISTS (SELECT 1 FROM issues i WHERE i.id::text = subject ->> 'issue_id') THEN RETURN NULL; END IF;
  IF (subject ->> 'is_draft')::boolean THEN RETURN NULL; END IF;
  IF TG_OP = 'UPDATE' THEN
    FOR part IN SELECT n.key, o.value AS old_value, n.value AS new_value FROM jsonb_each(becomes) n LEFT JOIN jsonb_each(was) o ON o.key = n.key
      WHERE n.value IS DISTINCT FROM o.value AND n.key NOT IN ('updated_at', 'updated_by', 'sort_order', 'next_sequence_id', 'comment_stripped', 'progress_snapshot', 'view_props')
    LOOP
      PERFORM queue_webhooks((subject ->> 'workspace_id')::uuid, event, 'updated', (subject ->> 'id')::uuid,
        webhook_change(part.key, part.old_value, part.new_value, COALESCE(subject ->> 'updated_by', subject ->> 'actor_id')::uuid, NULL, NULL));
    END LOOP;
  ELSE
    PERFORM queue_webhooks((subject ->> 'workspace_id')::uuid, event, CASE TG_OP WHEN 'INSERT' THEN 'created' ELSE 'deleted' END, (subject ->> 'id')::uuid,
      webhook_change(NULL, NULL, NULL, CASE TG_OP WHEN 'INSERT' THEN COALESCE(subject ->> 'actor_id', subject ->> 'created_by')::uuid END, NULL, NULL));
  END IF;
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN RAISE WARNING 'no webhook of % %: %', event, subject ->> 'id', SQLERRM; RETURN NULL;
END $$;
CREATE TRIGGER hook_issue AFTER DELETE ON issues FOR EACH ROW EXECUTE FUNCTION hook_row('issue');
CREATE TRIGGER hook_project AFTER INSERT OR UPDATE OR DELETE ON projects FOR EACH ROW EXECUTE FUNCTION hook_row('project');
CREATE TRIGGER hook_cycle AFTER INSERT OR UPDATE OR DELETE ON cycles FOR EACH ROW EXECUTE FUNCTION hook_row('cycle');
CREATE TRIGGER hook_module AFTER INSERT OR UPDATE OR DELETE ON modules FOR EACH ROW EXECUTE FUNCTION hook_row('module');
CREATE TRIGGER hook_comment AFTER INSERT OR UPDATE OR DELETE ON issue_comments FOR EACH ROW EXECUTE FUNCTION hook_row('issue_comment');

-- What a delivery carries: the thing as it is now, or only its id once it is gone.
CREATE FUNCTION webhook_body(d webhook_deliveries) RETURNS TEXT LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('event', d.event, 'action', d.action, 'webhook_id', w.id, 'workspace_id', w.workspace_id, 'workspace_slug', s.slug,
    'activity', d.activity, 'data', COALESCE(CASE WHEN d.action <> 'deleted' THEN CASE d.event
      WHEN 'issue' THEN (SELECT issue_row(i) || jsonb_build_object(
          'state', (SELECT jsonb_build_object('id', t.id, 'name', t.name, 'color', t.color, 'group', t.state_group) FROM states t WHERE t.id = i.state_id),
          'labels', (SELECT COALESCE(jsonb_agg(jsonb_build_object('id', l.id, 'name', l.name, 'color', l.color) ORDER BY l.name), '[]') FROM issue_labels x JOIN labels l ON l.id = x.label_id WHERE x.issue_id = i.id),
          'assignees', (SELECT COALESCE(jsonb_agg(person_brief(u) || jsonb_build_object('email', u.email) ORDER BY u.email), '[]') FROM issue_assignees x JOIN users u ON u.id = x.user_id WHERE x.issue_id = i.id))
        FROM issues i WHERE i.id = d.entity_id)
      WHEN 'project' THEN (SELECT project_answer(p, NULL) FROM projects p WHERE p.id = d.entity_id)
      WHEN 'cycle' THEN (SELECT cycle_answer(c) FROM cycles c WHERE c.id = d.entity_id)
      WHEN 'module' THEN (SELECT module_answer(m) FROM modules m WHERE m.id = d.entity_id)
      WHEN 'issue_comment' THEN (SELECT comment_answer(c) FROM issue_comments c WHERE c.id = d.entity_id)
    END END, jsonb_build_object('id', d.entity_id)))::text
  FROM webhooks w JOIN workspaces s ON s.id = w.workspace_id WHERE w.id = d.webhook_id
$$;

-- A webhook that is turned off gets nothing of what waited for it.
CREATE FUNCTION drop_deliveries() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN DELETE FROM webhook_deliveries WHERE webhook_id = NEW.id; RETURN NULL; END $$;
CREATE TRIGGER drop_deliveries AFTER UPDATE ON webhooks FOR EACH ROW WHEN (OLD.is_active AND NOT NEW.is_active) EXECUTE FUNCTION drop_deliveries();
