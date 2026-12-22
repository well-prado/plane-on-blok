-- Only a path on this site, as safeNext does for the sign-in forms.
SELECT CASE WHEN :next ~ '^/([^/\\[:cntrl:]][^[:cntrl:]]*)?$' THEN :next ELSE '/' END AS path
