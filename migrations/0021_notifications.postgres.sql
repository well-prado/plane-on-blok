-- A person's inbox fills itself: each change of a work item, each comment and each mention tells who
-- made, was given or follows the item. It is done by triggers, so no route can forget it, and at the end of the
-- transaction, when the item has its assignees and followers.
ALTER TABLE notifications ADD COLUMN sender TEXT NOT NULL DEFAULT 'in_app:issue_activities:subscribed',
  ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();
CREATE INDEX notifications_inbox ON notifications (receiver_id, workspace_id, created_at DESC);
CREATE INDEX issue_activities_by_issue ON issue_activities (issue_id, created_at);

CREATE FUNCTION person_brief(u users) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT user_answer(u) - ARRAY['email', 'username', 'is_email_verified', 'is_password_autoset', 'user_timezone', 'last_login_medium', 'last_login_time',
    'date_joined', 'is_active', 'cover_image', 'cover_image_url']
$$;

CREATE FUNCTION notification_answer(n notifications) RETURNS JSONB LANGUAGE sql STABLE AS $$
  SELECT row_answer(to_jsonb(n)) || jsonb_build_object('workspace', n.workspace_id, 'project', n.project_id, 'receiver', n.receiver_id,
    'triggered_by', n.sender_id, 'triggered_by_details', (SELECT person_brief(u) FROM users u WHERE u.id = n.sender_id),
    'is_mentioned_notification', n.sender LIKE '%mentioned%', 'is_inbox_issue', intake.pending, 'is_intake_issue', intake.pending,
    'message_html', '<p></p>', 'message_stripped', NULL, 'created_by', NULL, 'updated_by', NULL, 'deleted_at', NULL)
  FROM (SELECT EXISTS (SELECT 1 FROM intake_issues i WHERE i.issue_id = n.entity_identifier AND i.status IN (-2, 0, 2)) AS pending) intake
$$;

-- The people a text mentions: <mention-component entity_name="user_mention" entity_identifier="<id>">.
CREATE FUNCTION mentioned_people(html TEXT) RETURNS SETOF UUID LANGUAGE sql IMMUTABLE AS $$
  SELECT DISTINCT (id.found)[1]::uuid
  FROM regexp_matches(COALESCE(html, ''), '<mention-component\M[^>]*>', 'g') tag (found),
    LATERAL regexp_matches(tag.found[1], '\mentity_identifier="([0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})"') id (found)
  WHERE tag.found[1] LIKE '%entity_name="user_mention"%'
$$;

-- Tells `people` about one change of a work item; whoever made it, and who may not open its project, is left out.
CREATE FUNCTION notify_people(item UUID, actor UUID, people UUID[], mentioned BOOLEAN, title TEXT, change JSONB) RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO notifications (id, workspace_id, project_id, receiver_id, sender_id, title, message, sender, entity_name, entity_identifier, data)
  SELECT gen_random_uuid(), i.workspace_id, i.project_id, person.id, (SELECT u.id FROM users u WHERE u.id = actor), title, '',
    'in_app:issue_activities:' || CASE WHEN mentioned THEN 'mentioned' WHEN i.created_by = person.id THEN 'created'
      WHEN EXISTS (SELECT 1 FROM issue_assignees a WHERE a.issue_id = i.id AND a.user_id = person.id) THEN 'assigned' ELSE 'subscribed' END,
    'issue', i.id, jsonb_build_object('issue_activity', change || jsonb_build_object('actor', actor), 'issue', jsonb_build_object('id', i.id, 'name', i.name,
      'identifier', p.identifier, 'sequence_id', i.sequence_id, 'state_name', s.name, 'state_group', s.state_group, 'project_id', p.id))
  FROM issues i JOIN projects p ON p.id = i.project_id JOIN states s ON s.id = i.state_id, (SELECT DISTINCT unnest(people) AS id) person
  WHERE i.id = item AND NOT i.is_draft AND person.id IS DISTINCT FROM actor
    AND p.id IN (SELECT open_projects(i.workspace_id, person.id))
$$;

-- Whoever is mentioned in an item follows it from then on.
CREATE FUNCTION follow_issue(item UUID, people UUID[]) RETURNS VOID LANGUAGE sql AS $$
  INSERT INTO issue_subscribers (issue_id, user_id)
  SELECT i.id, person FROM issues i, unnest(people) person
  WHERE i.id = item AND i.project_id IN (SELECT open_projects(i.workspace_id, person)) ON CONFLICT DO NOTHING
$$;

-- An inbox that cannot be written must not undo the edit it tells about: each trigger only warns.
CREATE FUNCTION tell_activity() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE shown JSONB;
BEGIN
  IF COALESCE(NEW.field, '') IN ('comment', 'description', 'vote', 'reaction', 'draft') THEN RETURN NULL; END IF;
  shown := activity_answer(NEW);
  IF NEW.field = 'assignees' AND NEW.new_identifier IS NOT NULL THEN PERFORM follow_issue(NEW.issue_id, ARRAY[NEW.new_identifier]); END IF;
  PERFORM notify_people(NEW.issue_id, NEW.actor_id, ARRAY(SELECT s.user_id FROM issue_subscribers s WHERE s.issue_id = NEW.issue_id
      UNION SELECT a.user_id FROM issue_assignees a WHERE a.issue_id = NEW.issue_id UNION SELECT i.created_by FROM issues i WHERE i.id = NEW.issue_id),
    FALSE, NEW.comment, jsonb_build_object('id', NEW.id, 'verb', NEW.verb, 'issue_comment', '',
      'field', CASE WHEN NEW.verb = 'created' AND COALESCE(NEW.field, 'issue') = 'issue' THEN 'None' ELSE COALESCE(NEW.field, 'None') END,
      'old_value', COALESCE(shown ->> 'old_value', ''), 'new_value', COALESCE(shown ->> 'new_value', ''),
      'old_identifier', COALESCE(to_jsonb(NEW.old_identifier), shown -> 'old_identifier'), 'new_identifier', COALESCE(to_jsonb(NEW.new_identifier), shown -> 'new_identifier')));
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN RAISE WARNING 'no notification of activity %: %', NEW.id, SQLERRM; RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER tell_activity AFTER INSERT ON issue_activities DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION tell_activity();

CREATE FUNCTION tell_comment() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  before TEXT := CASE WHEN TG_OP = 'UPDATE' THEN OLD.comment_html END;
  named UUID[] := ARRAY(SELECT mentioned_people(NEW.comment_html) EXCEPT SELECT mentioned_people(before));
  change JSONB := jsonb_build_object('id', NEW.id, 'verb', CASE TG_OP WHEN 'INSERT' THEN 'created' ELSE 'updated' END, 'field', 'comment',
    'old_value', COALESCE(before, ''), 'new_value', NEW.comment_html, 'issue_comment', NEW.comment_stripped, 'old_identifier', NULL, 'new_identifier', NEW.id);
BEGIN
  IF before IS NOT DISTINCT FROM NEW.comment_html THEN RETURN NULL; END IF;
  PERFORM notify_people(NEW.issue_id, NEW.actor_id, ARRAY(SELECT x FROM (SELECT s.user_id FROM issue_subscribers s WHERE s.issue_id = NEW.issue_id
      UNION SELECT a.user_id FROM issue_assignees a WHERE a.issue_id = NEW.issue_id UNION SELECT i.created_by FROM issues i WHERE i.id = NEW.issue_id) known (x)
      WHERE NOT x = ANY (named)), FALSE, CASE TG_OP WHEN 'INSERT' THEN 'created a comment' ELSE 'updated a comment' END, change);
  PERFORM follow_issue(NEW.issue_id, named || NEW.actor_id);
  PERFORM notify_people(NEW.issue_id, NEW.actor_id, named, TRUE, 'mentioned you in a comment', change);
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN RAISE WARNING 'no notification of comment %: %', NEW.id, SQLERRM; RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER tell_comment AFTER INSERT OR UPDATE ON issue_comments DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION tell_comment();

CREATE FUNCTION tell_mentions() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
  before TEXT := CASE WHEN TG_OP = 'UPDATE' THEN OLD.description_html END;
  named UUID[];
BEGIN
  IF NEW.is_draft OR before IS NOT DISTINCT FROM NEW.description_html OR NEW.description_html NOT LIKE '%<mention-component%' THEN RETURN NULL; END IF;
  named := ARRAY(SELECT mentioned_people(NEW.description_html) EXCEPT SELECT mentioned_people(before));
  PERFORM follow_issue(NEW.id, named);
  PERFORM notify_people(NEW.id, COALESCE(NEW.updated_by, NEW.created_by), named, TRUE, 'mentioned you in the work item', jsonb_build_object('id', NEW.id,
    'verb', 'updated', 'field', 'description', 'old_value', '', 'new_value', NEW.description_html, 'old_identifier', NULL, 'new_identifier', NULL));
  RETURN NULL;
EXCEPTION WHEN OTHERS THEN RAISE WARNING 'no notification of the mentions in %: %', NEW.id, SQLERRM; RETURN NULL;
END $$;
CREATE CONSTRAINT TRIGGER tell_mentions AFTER INSERT OR UPDATE ON issues DEFERRABLE INITIALLY DEFERRED FOR EACH ROW EXECUTE FUNCTION tell_mentions();
