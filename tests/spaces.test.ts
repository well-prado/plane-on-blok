// Plane's public pages (/spaces): what an anonymous visitor reads of a published project, what a
// signed-in one may write, and that neither reaches anything the board does not show.
//
//   PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres bun tests/spaces.test.ts
import assert from "node:assert/strict";
import { existsSync } from "node:fs";
import { join } from "node:path";
import { APP, startPlane } from "./plane-server.ts";

const plane = await startPlane({ issues: 7 });
const { base, call, projectId, slug, issues, sql } = plane;
const P = `/api/workspaces/${slug}/projects/${projectId}`;
const nobody = null;
const ok = async (method: string, path: string, body?: unknown, as?: string | null) => {
  const r = await call(method, path, body, as);
  assert.ok(r.status < 300, `${method} ${path}: ${r.status} ${r.text}`);
  return r.json;
};
const status = async (method: string, path: string, body?: unknown, as?: string | null) => (await call(method, path, body, as)).status;

try {
  // 1. Publishing, as the web app's Publish dialog does it
  assert.deepEqual(await ok("GET", `${P}/project-deploy-boards/`), {}, "an unpublished project has no board");
  assert.equal((await ok("GET", P)).anchor, null);
  const view_props = { list: true, kanban: false };
  const board = await ok("POST", `${P}/project-deploy-boards/`, { is_comments_enabled: true, is_reactions_enabled: true, is_votes_enabled: true, view_props });
  assert.match(board.anchor, /^[0-9a-f]{32}$/);
  assert.deepEqual(board.view_props, view_props);
  assert.equal((await ok("GET", `${P}/project-deploy-boards/`)).id, board.id);
  assert.equal((await ok("GET", P)).anchor, board.anchor);
  assert.equal((await ok("GET", `/api/workspaces/${slug}/projects`))[0].anchor, board.anchor);
  assert.equal(await status("POST", `${P}/project-deploy-boards/`, { anchor: "../x" }), 422);
  const A = `/api/public/anchor/${board.anchor}`;
  console.log("✔ 1. A project is published with its layouts, and the web app sees its link");

  // 2. What anyone with the link reads
  const settings = await ok("GET", `${A}/settings/`, undefined, nobody);
  assert.equal(settings.entity_name, "project");
  assert.equal(settings.workspace_detail.slug, slug);
  assert.equal((await ok("GET", `${A}/meta/`, undefined, nobody)).name, "Core");
  const states = await ok("GET", `${A}/states/`, undefined, nobody);
  assert.deepEqual(states.map((s: any) => s.group), ["backlog", "unstarted", "started", "completed", "cancelled"]);
  for (const list of ["labels", "cycles", "modules"]) assert.deepEqual(await ok("GET", `${A}/${list}/`, undefined, nobody), []);
  assert.deepEqual((await ok("GET", `${A}/members/`, undefined, nobody)).map((m: any) => m.member__display_name), ["Ada"]);
  console.log("✔ 2. Settings, states, labels, members, cycles and modules are read without a sign-in");

  // 3. The issue list: pages, groups and filters
  const label = (await ok("POST", `${P}/issue-labels`, { name: "Bug" })).id;
  await ok("PATCH", `${P}/issues/${issues[0].id}`, { priority: "urgent", label_ids: [label], state_id: states[2].id });
  const list = (query: string) => ok("GET", `${A}/issues/?${query}`, undefined, nobody);
  const first = await list("per_page=3&cursor=3:0:0");
  assert.deepEqual(first.results.map((i: any) => i.sequence_id), [7, 6, 5]);
  assert.deepEqual([first.total_count, first.total_pages, first.next_cursor, first.next_page_results, first.prev_page_results], [7, 3, "3:1:0", true, false]);
  const last = await list("per_page=3&cursor=3:2:0");
  assert.deepEqual([last.results.length, last.next_page_results, last.prev_page_results], [1, false, true]);
  const grouped = await list("group_by=state_id&per_page=4&cursor=4:0:0");
  assert.equal(grouped.grouped_by, "state_id");
  assert.equal(Object.keys(grouped.results).length, 5, "every state has its group, empty or not");
  assert.deepEqual([grouped.results[states[0].id].results.length, grouped.results[states[0].id].total_results], [4, 6]);
  assert.equal(grouped.results[states[2].id].results[0].id, issues[0].id);
  assert.equal((await list(`state=${states[0].id}&per_page=4&cursor=4:1:0`)).results.length, 2, "the rest of one group");
  for (const filter of ["priority=urgent,high", `labels=${label}`, `state=${states[2].id}`]) {
    const { results } = await list(filter);
    assert.deepEqual(results.map((i: any) => [i.id, i.label_ids]), [[issues[0].id, [label]]], filter);
  }
  for (const bad of ["cursor=x", "per_page=100000", "group_by=created_by"]) assert.equal(await status("GET", `${A}/issues/?${bad}`, undefined, nobody), 400, bad);
  assert.ok(!JSON.stringify(first).includes("ada@acme.dev"), "no email reaches a public answer");
  console.log("✔ 3. Issues come in pages, per state and filtered");

  // 4. A visitor of another workspace signs up on /spaces and takes part
  await sql`INSERT INTO instance_configurations (key, value) VALUES ('ENABLE_SIGNUP', '1') ON CONFLICT (key) DO UPDATE SET value = '1'`;
  const form = (path: string, fields: Record<string, string>) =>
    fetch(`${base}/auth/spaces/${path}/`, { method: "POST", redirect: "manual", headers: { accept: "text/html" }, body: new URLSearchParams(fields) });
  const bobs = { email: "bob@else.dev", password: "a long password", next_path: `/issues/${board.anchor}` };
  const signUp = await form("sign-up", bobs);
  assert.deepEqual([signUp.status, signUp.headers.get("location")], [302, `/spaces/issues/${board.anchor}`]);
  const signIn = await form("sign-in", bobs);
  assert.equal(signIn.headers.get("location"), `/spaces/issues/${board.anchor}`);
  const bob = /session-id=([^;]+)/.exec(signIn.headers.getSetCookie().join())![1];
  assert.match((await form("sign-in", { ...bobs, password: "wrong" })).headers.get("location")!, /^\/spaces\/\?error_code=5065&/);
  assert.match((await form("sign-in", { ...bobs, next_path: "//evil.example" })).headers.get("location")!, /^\/spaces\/$/);
  const signOut = await form("sign-out", { next_path: `/issues/${board.anchor}` });
  assert.deepEqual([signOut.status, signOut.headers.get("location")], [302, `/spaces/issues/${board.anchor}`]);
  assert.match(signOut.headers.getSetCookie().join(), /session-id=; HttpOnly; Secure; Max-Age=0/);
  assert.equal((await form("sign-out", { next_path: "/\t/evil.example" })).headers.get("location"), "/spaces/");

  const issue = `${A}/issues/${issues[1].id}`;
  assert.equal(await status("POST", `${issue}/votes/`, { vote: 1 }, nobody), 401);
  await ok("POST", `${issue}/votes/`, { vote: 1 }, bob);
  await ok("POST", `${issue}/votes/`, { vote: -1 }, bob);
  assert.equal(await status("POST", `${issue}/votes/`, { vote: 5 }, bob), 422);
  await ok("POST", `${issue}/reactions/`, { reaction: "128077" }, bob);
  await ok("POST", `${issue}/reactions/`, { reaction: "128077" }, bob);
  const detail = await ok("GET", `${issue}/`, undefined, nobody);
  assert.equal(detail.description_html, "<p></p>");
  assert.deepEqual(detail.vote_items.map((v: any) => [v.vote, v.actor_details.display_name]), [[-1, "bob"]]);
  assert.deepEqual(detail.reaction_items.map((r: any) => r.reaction), ["128077"]);
  assert.equal(await status("DELETE", `${issue}/votes/`, undefined, bob), 204);
  assert.equal(await status("DELETE", `${issue}/reactions/128077/`, undefined, bob), 204);
  assert.deepEqual(await ok("GET", `${issue}/votes/`, undefined, nobody), []);
  assert.deepEqual(await ok("GET", `${issue}/reactions/`, undefined, nobody), []);
  console.log("✔ 4. A visitor signs in on /spaces, votes and reacts, and takes both back");

  // 5. Comments: public ones only, cleaned, edited by their author alone
  await ok("POST", `${P}/issues/${issues[1].id}/comments`, { comment_html: "<p>team only</p>" });
  const comment = await ok("POST", `${issue}/comments/`, { comment_html: '<p onclick="x()">Oi <b>time</b><script>alert(1)</script></p>', access: "INTERNAL", actor: plane.userId }, bob);
  assert.equal(comment.comment_html, "<p>Oi <b>time</b></p>");
  assert.deepEqual([comment.access, comment.actor_detail.display_name, comment.is_member], ["EXTERNAL", "bob", false]);
  await ok("POST", `${A}/comments/${comment.id}/reactions/`, { reaction: "128640" }, bob);
  const read = await ok("GET", `${issue}/comments/`, undefined, nobody);
  assert.deepEqual(read.map((c: any) => [c.id, c.comment_reactions.map((r: any) => r.reaction)]), [[comment.id, ["128640"]]]);
  assert.equal(await status("DELETE", `${A}/comments/${comment.id}/reactions/128640/`, undefined, bob), 204);
  assert.equal(await status("PATCH", `${issue}/comments/${comment.id}/`, { comment_html: "<p>hijack</p>" }), 404, "Ada did not write it");
  assert.equal(await status("DELETE", `${issue}/comments/${comment.id}/`), 404);
  assert.equal((await ok("PATCH", `${issue}/comments/${comment.id}/`, { comment_html: "<p>Olá</p>" }, bob)).comment_html, "<p>Olá</p>");
  assert.equal(await status("DELETE", `${issue}/comments/${comment.id}/`, undefined, bob), 204);
  assert.deepEqual(await ok("GET", `${issue}/comments/`, undefined, nobody), []);
  console.log("✔ 5. Public comments are cleaned and only their author changes them; the team's stay hidden");

  // 6. Files: only the ones a shown issue embeds
  const upload = async (name: string) => (await ok("POST", `/api/assets/v2/workspaces/${slug}/projects/${projectId}/`, { name, type: "image/png", content: name })).id;
  const [shown, secret] = [await upload("shown.png"), await upload("secret.png")];
  await ok("PATCH", `${P}/issues/${issues[1].id}`, { description_html: `<image-component src="${shown}"></image-component>` });
  const file = (id: string) => fetch(`${base}/api/public/assets/v2/anchor/${board.anchor}/${id}/`);
  const image = await file(shown);
  assert.equal(await image.text(), "shown.png");
  assert.deepEqual(["content-type", "content-disposition", "x-content-type-options", "content-security-policy"].map((h) => image.headers.get(h)),
    ["image/png", 'inline; filename="shown.png"', "nosniff", "default-src 'none'; sandbox"]);
  assert.equal((await file(secret)).status, 404);
  // A visitor's image goes with their comment, and is theirs alone to take back.
  const F = `/api/public/assets/v2/anchor/${board.anchor}`;
  const asked = { name: "me.png", type: "image/png", size: 4, entity_type: "COMMENT_DESCRIPTION", entity_identifier: "" };
  assert.equal(await status("POST", `${F}/`, asked, nobody), 401);
  assert.equal(await status("POST", `${F}/`, { ...asked, type: "text/html" }, bob), 422);
  assert.equal(await status("POST", `${F}/`, { ...asked, entity_type: "PROJECT_COVER" }, bob), 422);
  assert.equal(await status("POST", `${F}/`, { ...asked, entity_identifier: comment.id }, bob), 404, "the comment is gone");
  const sent = await ok("POST", `${F}/`, asked, bob);
  assert.equal(await status("PATCH", `${F}/${sent.asset_id}/`, {}, bob), 404, "its bytes have not arrived");
  const bytes = new FormData();
  bytes.append("file", new Blob(["\x89PNG"], { type: "image/png" }), "me.png");
  assert.equal((await fetch(`${base}${sent.upload_data.url}`, { method: "POST", headers: { authorization: `Bearer ${bob}` }, body: bytes })).status, 204);
  assert.equal(await status("PATCH", `${F}/${sent.asset_id}/`, {}, bob), 204);
  assert.equal((await file(sent.asset_id)).status, 404, "no comment shows it yet");
  const withImage = await ok("POST", `${issue}/comments/`, { comment_html: `<p>veja</p><image-component src="${sent.asset_id}" onload="x()" id="1"></image-component>` }, bob);
  assert.equal(withImage.comment_html, `<p>veja</p><image-component src="${sent.asset_id}"></image-component>`);
  assert.equal(await status("POST", `${F}/${withImage.id}/bulk/`, { asset_ids: [sent.asset_id] }, bob), 204);
  assert.equal(await status("POST", `${F}/${withImage.id}/bulk/`, { asset_ids: [sent.asset_id] }), 404, "Ada did not write it");
  assert.equal((await file(sent.asset_id)).status, 200);
  assert.equal(await status("DELETE", `${F}/${sent.asset_id}/`), 404, "nor sent it");
  assert.equal(await status("DELETE", `${F}/${sent.asset_id}/`, undefined, bob), 204);
  assert.equal((await file(sent.asset_id)).status, 404);
  assert.equal(await status("POST", `${F}/restore/${sent.asset_id}/`, {}, bob), 204);
  assert.equal((await file(sent.asset_id)).status, 200);
  console.log("✔ 6. A board serves the files its issues embed and no other");

  // 7. What the board does not show: another project's issues, archived ones, drafts
  const other = await ok("POST", `/api/workspaces/${slug}/projects`, { identifier: "SEC", name: "Secret" });
  const hidden = await ok("POST", `/api/workspaces/${slug}/projects/${other.id}/issues`, { name: "Secret" });
  await sql`UPDATE issues SET archived_at = NOW() WHERE id = ${issues[2].id}`;
  await sql`UPDATE issues SET is_draft = TRUE WHERE id = ${issues[3].id}`;
  for (const id of [hidden.id, issues[2].id, issues[3].id]) {
    assert.equal(await status("GET", `${A}/issues/${id}/`, undefined, nobody), 404);
    assert.equal(await status("POST", `${A}/issues/${id}/votes/`, { vote: 1 }, bob), 404);
    assert.equal(await status("POST", `${A}/issues/${id}/reactions/`, { reaction: "1" }, bob), 404);
    assert.equal(await status("POST", `${A}/issues/${id}/comments/`, { comment_html: "<p>x</p>" }, bob), 404);
  }
  assert.equal((await list("")).total_count, 5);
  const lookup = `/api/public/workspaces/${slug}/projects/${projectId}/anchor/`;
  assert.equal(await status("GET", lookup, undefined, nobody), 401);
  assert.equal(await status("GET", lookup, undefined, bob), 404, "only a member finds the link by project");
  assert.equal((await ok("GET", lookup)).anchor, board.anchor);
  console.log("✔ 7. Nothing outside the board is read or written through it");

  // 8. The switches of the Publish dialog, and unpublishing
  const B = `${P}/project-deploy-boards/${board.id}/`;
  assert.equal(await status("PATCH", B, { is_votes_enabled: false }, bob), 403);
  const off = await ok("PATCH", B, { is_votes_enabled: false, is_reactions_enabled: false, is_comments_enabled: false });
  assert.deepEqual([off.anchor, off.view_props], [board.anchor, view_props]);
  assert.equal(await status("POST", `${issue}/votes/`, { vote: 1 }, bob), 404);
  assert.equal(await status("POST", `${issue}/reactions/`, { reaction: "1" }, bob), 404);
  assert.equal(await status("POST", `${issue}/comments/`, { comment_html: "<p>x</p>" }, bob), 404);
  assert.equal(await status("DELETE", B, undefined, bob), 403);
  assert.equal(await status("DELETE", B), 204);
  assert.equal(await status("GET", `${A}/settings/`, undefined, nobody), 404);
  assert.equal((await ok("GET", P)).anchor, null);
  console.log("✔ 8. Each switch closes its writes, and an unpublished link is gone");

  // 9. The pages themselves (public/ is built by the Dockerfile only)
  if (["index.html", "spaces/index.html"].every((f) => existsSync(join(APP, "public", f)))) {
    for (const path of ["/spaces/", `/spaces/issues/${board.anchor}`, `/spaces/${slug}/${projectId}`]) {
      const page = await fetch(`${base}${path}`, { headers: { accept: "text/html" } });
      assert.equal(page.status, 200, path);
      assert.match(await page.text(), /\/spaces\/assets\//, path);
    }
    console.log("✔ 9. Every /spaces address opens the Spaces app");
  } else console.log("- 9. Pages skipped: public/spaces is not built in this checkout");
  console.log("\nPlane Spaces: every check passed");
} catch (err) {
  console.error(`--- server log ---\n${plane.logs().slice(-4000)}`);
  throw err;
} finally {
  await plane.stop();
}
