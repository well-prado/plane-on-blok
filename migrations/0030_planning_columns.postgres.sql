-- What cycles, modules, views, pages, estimates and favorites keep besides their names.

ALTER TABLE cycles
  ADD COLUMN view_props JSONB NOT NULL DEFAULT '{}', ADD COLUMN logo_props JSONB NOT NULL DEFAULT '{}',
  ADD COLUMN progress_snapshot JSONB NOT NULL DEFAULT '{}', ADD COLUMN version INTEGER NOT NULL DEFAULT 1,
  ADD COLUMN updated_by UUID;

ALTER TABLE modules
  ADD COLUMN description_text JSONB, ADD COLUMN description_html JSONB,
  ADD COLUMN view_props JSONB NOT NULL DEFAULT '{}', ADD COLUMN logo_props JSONB NOT NULL DEFAULT '{}',
  ADD COLUMN updated_by UUID;

ALTER TABLE module_links
  ADD COLUMN metadata JSONB NOT NULL DEFAULT '{}', ADD COLUMN updated_by UUID,
  ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE issue_views
  ADD COLUMN rich_filters JSONB NOT NULL DEFAULT '{}', ADD COLUMN logo_props JSONB NOT NULL DEFAULT '{}',
  ADD COLUMN updated_by UUID;

ALTER TABLE pages
  ADD COLUMN parent_id UUID, ADD COLUMN logo_props JSONB NOT NULL DEFAULT '{}',
  ADD COLUMN view_props JSONB NOT NULL DEFAULT '{"full_width": false}', ADD COLUMN updated_by UUID;

ALTER TABLE estimates
  ADD COLUMN last_used BOOLEAN NOT NULL DEFAULT FALSE, ADD COLUMN created_by UUID, ADD COLUMN updated_by UUID,
  ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW();

ALTER TABLE user_favorites ADD COLUMN project_id UUID REFERENCES projects(id) ON DELETE CASCADE;

CREATE TABLE module_members (
  module_id UUID NOT NULL REFERENCES modules(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  PRIMARY KEY (module_id, user_id)
);

CREATE TABLE page_labels (
  page_id UUID NOT NULL REFERENCES pages(id) ON DELETE CASCADE,
  label_id UUID NOT NULL REFERENCES labels(id) ON DELETE CASCADE,
  PRIMARY KEY (page_id, label_id)
);

-- How one person sees the work items of a cycle, or of a module: only the parts they changed.
CREATE TABLE cycle_user_properties (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  cycle_id UUID NOT NULL REFERENCES cycles(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  props JSONB NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (cycle_id, user_id)
);

CREATE TABLE module_user_properties (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  module_id UUID NOT NULL REFERENCES modules(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  props JSONB NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (module_id, user_id)
);

-- A work item names its point by id (issues.estimate_point), so a point is a row of its own; the
-- ones kept in estimates.points move here, and that column is not read any more.
CREATE TABLE estimate_points (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  estimate_id UUID NOT NULL REFERENCES estimates(id) ON DELETE CASCADE,
  key INTEGER NOT NULL DEFAULT 0,
  value TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  created_by UUID,
  updated_by UUID,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX idx_estimate_points_estimate ON estimate_points (estimate_id, key);

INSERT INTO estimate_points (id, estimate_id, key, value, description)
SELECT CASE WHEN p.point ->> 'id' ~* '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$'
    AND ROW_NUMBER() OVER (PARTITION BY lower(p.point ->> 'id') ORDER BY e.created_at, p.place) = 1
    THEN (p.point ->> 'id')::uuid ELSE gen_random_uuid() END,
  e.id, p.place, COALESCE(p.point ->> 'value', ''), COALESCE(p.point ->> 'description', '')
FROM estimates e, jsonb_array_elements(CASE WHEN jsonb_typeof(e.points) = 'array' THEN e.points ELSE '[]' END) WITH ORDINALITY p (point, place);

-- A work item is in one cycle at most. One that was put in several stays in the newest.
DELETE FROM cycle_issues x USING cycles c
WHERE c.id = x.cycle_id AND EXISTS (
  SELECT 1 FROM cycle_issues y JOIN cycles d ON d.id = y.cycle_id
  WHERE y.issue_id = x.issue_id AND (d.created_at, d.id) > (c.created_at, c.id));
CREATE UNIQUE INDEX cycle_issues_one_cycle ON cycle_issues (issue_id);
CREATE INDEX idx_module_issues_issue ON module_issues (issue_id);

-- A thing is a person's favorite once.
UPDATE user_favorites f SET project_id = COALESCE(
  (SELECT p.id FROM projects p WHERE f.entity_type = 'project' AND p.id = f.entity_identifier),
  (SELECT c.project_id FROM cycles c WHERE f.entity_type = 'cycle' AND c.id = f.entity_identifier),
  (SELECT m.project_id FROM modules m WHERE f.entity_type = 'module' AND m.id = f.entity_identifier),
  (SELECT v.project_id FROM issue_views v WHERE f.entity_type = 'view' AND v.id = f.entity_identifier),
  (SELECT p.project_id FROM pages p WHERE f.entity_type = 'page' AND p.id = f.entity_identifier));
DELETE FROM user_favorites f USING user_favorites g
WHERE g.user_id = f.user_id AND g.entity_type = f.entity_type AND g.entity_identifier = f.entity_identifier
  AND (g.created_at, g.id) < (f.created_at, f.id);
CREATE UNIQUE INDEX user_favorites_once ON user_favorites (user_id, entity_type, entity_identifier) WHERE entity_identifier IS NOT NULL;
