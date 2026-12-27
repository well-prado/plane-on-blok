-- Whether a notification waits to be emailed.
SELECT EXISTS (SELECT 1 FROM notice_mails WHERE due_at <= NOW()) AS due
