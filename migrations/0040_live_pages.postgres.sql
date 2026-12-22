-- Several people editing the same page at once. A page's text while it is edited is a Yjs
-- document: `state` holds every change up to `state_seq`, and page_live_updates the ones after it.
-- pages.description_html and pages.name stay what the rest of the API reads, saved from the document.
CREATE TABLE page_live (
  page_id UUID PRIMARY KEY REFERENCES pages(id) ON DELETE CASCADE,
  seq BIGINT NOT NULL DEFAULT 0,
  state BYTEA,
  state_seq BIGINT NOT NULL DEFAULT 0,
  -- The text and the title are numbered each time something other than the live editor writes them;
  -- while `*_done` is behind, an editor still has to bring that version into the document.
  html_rev BIGINT NOT NULL DEFAULT 1,
  html_done BIGINT NOT NULL DEFAULT 0,
  name_rev BIGINT NOT NULL DEFAULT 1,
  name_done BIGINT NOT NULL DEFAULT 0
);

CREATE TABLE page_live_updates (
  page_id UUID NOT NULL REFERENCES page_live(page_id) ON DELETE CASCADE,
  seq BIGINT NOT NULL,
  data BYTEA NOT NULL,
  user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (page_id, seq)
);

CREATE FUNCTION page_live_note_outside_write() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF current_setting('plane.live_save', TRUE) = 'on' THEN RETURN NULL; END IF;
  INSERT INTO page_live AS l (page_id, html_rev, name_rev) VALUES (NEW.id, 2, 2)
  ON CONFLICT (page_id) DO UPDATE SET
    html_rev = l.html_rev + (NEW.description_html IS DISTINCT FROM OLD.description_html)::int,
    name_rev = l.name_rev + (NEW.name IS DISTINCT FROM OLD.name)::int;
  RETURN NULL;
END $$;

CREATE TRIGGER page_live_outside_write AFTER UPDATE OF description_html, name ON pages FOR EACH ROW
WHEN (NEW.description_html IS DISTINCT FROM OLD.description_html OR NEW.name IS DISTINCT FROM OLD.name)
EXECUTE FUNCTION page_live_note_outside_write();

-- The page's live row, locked, so that the changes of one page are numbered one at a time.
CREATE FUNCTION page_live_lock(page UUID) RETURNS page_live LANGUAGE plpgsql AS $$
DECLARE live page_live;
BEGIN
  INSERT INTO page_live (page_id) VALUES (page) ON CONFLICT DO NOTHING;
  SELECT * INTO live FROM page_live WHERE page_id = page FOR UPDATE;
  RETURN live;
END $$;

-- Keeps one change and answers its number. `from_html` and `from_name` name the outside version the
-- change brings in: only the first editor to bring it counts, the others read what that one wrote.
CREATE FUNCTION page_live_append(page UUID, author UUID, change BYTEA, from_html BIGINT, from_name BIGINT)
RETURNS TABLE (accepted BOOLEAN, seq BIGINT) LANGUAGE plpgsql AS $$
DECLARE live page_live := page_live_lock(page);
BEGIN
  IF (from_html IS NOT NULL AND (from_html <> live.html_rev OR live.html_done >= live.html_rev))
    OR (from_name IS NOT NULL AND (from_name <> live.name_rev OR live.name_done >= live.name_rev)) THEN
    RETURN QUERY SELECT FALSE, live.seq;
    RETURN;
  END IF;
  INSERT INTO page_live_updates (page_id, seq, data, user_id) VALUES (page, live.seq + 1, change, author);
  UPDATE page_live l SET seq = live.seq + 1,
    html_done = COALESCE(from_html, l.html_done), name_done = COALESCE(from_name, l.name_done)
  WHERE l.page_id = page;
  RETURN QUERY SELECT TRUE, live.seq + 1;
END $$;

-- Saves the whole document, which holds every change up to `upto`, and the text and title made from it.
-- Refused while an outside version is still to be brought in: saving would write over it.
CREATE FUNCTION page_live_save(page UUID, author UUID, upto BIGINT, document BYTEA, html TEXT, title TEXT)
RETURNS BOOLEAN LANGUAGE plpgsql AS $$
DECLARE
  live page_live := page_live_lock(page);
  before TEXT;
  latest page_versions;
BEGIN
  IF live.html_done < live.html_rev OR live.name_done < live.name_rev OR upto < live.state_seq OR upto > live.seq THEN
    RETURN FALSE;
  END IF;
  UPDATE page_live SET state = document, state_seq = upto WHERE page_id = page;
  DELETE FROM page_live_updates u WHERE u.page_id = page AND u.seq <= upto;

  SELECT description_html INTO before FROM pages WHERE id = page;
  PERFORM set_config('plane.live_save', 'on', TRUE);
  UPDATE pages SET description_html = html, name = title, updated_at = NOW()
  WHERE id = page AND (description_html IS DISTINCT FROM html OR name IS DISTINCT FROM title);
  PERFORM set_config('plane.live_save', 'off', TRUE);

  -- As Plane does: one version per person and ten minutes, the last twenty kept.
  IF before IS DISTINCT FROM html THEN
    SELECT * INTO latest FROM page_versions v WHERE v.page_id = page ORDER BY v.created_at DESC LIMIT 1;
    IF latest.owned_by = author AND latest.created_at > NOW() - INTERVAL '10 minutes' THEN
      UPDATE page_versions SET description_html = html WHERE id = latest.id;
    ELSE
      INSERT INTO page_versions (id, page_id, description_html, owned_by) VALUES (gen_random_uuid(), page, html, author);
      DELETE FROM page_versions WHERE id IN (
        SELECT v.id FROM page_versions v WHERE v.page_id = page ORDER BY v.created_at DESC OFFSET 20);
    END IF;
  END IF;
  RETURN TRUE;
END $$;
