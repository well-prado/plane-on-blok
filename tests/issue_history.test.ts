// The history of a work item as Plane's web app reads it: comments by
// activity_type=issue-comment, state changes by name, and only what is new after created_at__gt.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/issue_history.test.ts
import assert from "node:assert/strict";
import { startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 1 });
const P = `/api/workspaces/${plane.slug}/projects/${plane.projectId}`;
const I = `${P}/issues/${plane.issues[0].id}`;
const ok = async (method: string, path: string, body?: unknown) => {
  const r = await plane.call(method, path, body);
  assert.ok(r.status < 300, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};

try {
  const started = (await ok("GET", `${P}/states`)).find((s: any) => s.group === "started");
  await ok("PATCH", I, { state_id: started.id });
  await ok("POST", `${I}/comments`, { comment_html: "<p>one</p>" });

  const comments = await ok("GET", `${I}/history/?activity_type=issue-comment`);
  assert.deepEqual(comments.map((c: any) => c.comment_html), ["<p>one</p>"]);
  await ok("POST", `${I}/comments`, { comment_html: "<p>two</p>" });
  const newer = await ok("GET", `${I}/history/?activity_type=issue-comment&created_at__gt=${encodeURIComponent(comments[0].created_at)}`);
  assert.deepEqual(newer.map((c: any) => c.comment_html), ["<p>two</p>"]);

  const changes = await ok("GET", `${I}/history/?activity_type=issue-property`);
  const state = changes.find((a: any) => a.field === "state");
  assert.equal(state.new_value, started.name);
  assert.equal(state.new_identifier, started.id);
  assert.ok(changes.every((a: any) => !a.comment_html), "no comment among the property changes");
  console.log("✔ Comments and state names are in the history the web app reads");
} finally {
  await plane.stop();
}
