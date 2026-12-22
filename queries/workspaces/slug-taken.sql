SELECT EXISTS (SELECT 1 FROM workspaces w WHERE w.slug = lower(btrim(:slug::text))) AS taken,
  NOT EXISTS (SELECT 1 FROM workspaces w WHERE w.slug = lower(btrim(:slug::text))) AS free
