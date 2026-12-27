-- Notifications that also go by email: a mention, and being given a work item. The mail waits a minute, so
-- that who reads it in the inbox meanwhile gets none, and what happened together to one item is one email.
CREATE TABLE notice_mails (
  notification_id UUID PRIMARY KEY REFERENCES notifications(id) ON DELETE CASCADE,
  due_at TIMESTAMPTZ NOT NULL DEFAULT NOW() + INTERVAL '1 minute'
);
CREATE INDEX notice_mails_due ON notice_mails (due_at);

CREATE FUNCTION mail_notice() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO notice_mails (notification_id) VALUES (NEW.id);
  RETURN NULL;
END $$;
CREATE TRIGGER mail_notice AFTER INSERT ON notifications FOR EACH ROW
WHEN (NEW.sender LIKE '%:mentioned' OR (NEW.data #>> '{issue_activity,field}' = 'assignees' AND NEW.data #>> '{issue_activity,new_identifier}' = NEW.receiver_id::text))
EXECUTE FUNCTION mail_notice();
