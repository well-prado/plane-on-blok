// Calls every http route of the app once, aliases included, with real ids, and reports what broke: a 5xx, a read
// that is not a 200, a route that requires a sign-in and answers an anonymous caller, or a route
// of a workspace, or for admins, that answers someone who is neither.
import { randomBytes } from "node:crypto";
import { Glob } from "bun";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { APP, type Plane } from "./plane-server.ts";

interface Route {
  id: string;
  method: string;
  path: string;
  auth: string;
  /** The rule of blok.json `access` the route names. */
  access: string;
}

function routes(): Route[] {
  const found: Route[] = [];
  for (const file of new Glob("workflows/**/*.json").scanSync(APP)) {
    const http = JSON.parse(readFileSync(join(APP, file), "utf8")).trigger?.http;
    if (!http) continue;
    for (const alias of [{}, ...(http.aliases ?? [])]) {
      found.push({ id: file, method: http.method, path: http.path, ...alias, auth: http.auth?.mode ?? "public", access: http.auth?.access });
    }
  }
  // Reads first, then edits and creates, and what removes, archives or leaves last.
  const last = /\/(archive|leave|sign-out|bulk-delete-issues|bulk-archive-issues)$/;
  const rank = (r: Route) =>
    r.method === "DELETE" ? (/projects\/:project_id$/.test(r.path) ? 5 : 4) : last.test(r.path) ? 3 : ["GET", "PATCH", "POST"].indexOf(r.method);
  return found.sort((a, b) => rank(a) - rank(b) || a.path.localeCompare(b.path));
}

/** One of each thing a route can name, made through the API. */
async function fixtures(p: Plane) {
  const ws = `/api/workspaces/${p.slug}`;
  const proj = `${ws}/projects/${p.projectId}`;
  const issue = p.issues[0].id;
  const make = async (path: string, body: unknown) => {
    const r = await p.call("POST", path, body);
    if (r.status >= 300 || !r.json) throw new Error(`fixture ${path}: ${r.status} ${r.text}`);
    return r.json;
  };
  const id = async (path: string, body: unknown): Promise<string> => (await make(path, body)).id;
  const states = (await p.call("GET", `${proj}/states`)).json;
  const pages = await id(`${proj}/pages`, { name: "Page" });
  await p.call("PATCH", `${proj}/pages/${pages}/description`, { description_html: "<p>v2</p>" });
  const workspace: string = (await p.call("GET", ws)).json.id;
  const notification = crypto.randomUUID(); // its own, sent to the caller, whom nothing they do notifies
  await p.sql`INSERT INTO notifications (id, workspace_id, receiver_id, title) VALUES (${notification}, ${workspace}, ${p.userId}, 'Hi')`;
  const board = await make(`${proj}/project-deploy-boards/`, { anchor: "core-public" });
  const shown = await make(`/api/public/anchor/core-public/issues/${issue}/comments/`, { comment_html: "<p>hi</p>" });
  const asset = await id(`/api/assets/v2/workspaces/${p.slug}/projects/${p.projectId}`, { name: "a.txt", type: "text/plain", content: "a" });
  const image = await id("/api/assets/v2/user-assets", { name: "me.png", type: "image/png", content: "a", entity_type: "USER_AVATAR" });
  await p.call("PATCH", `${proj}/issues/${issue}`, { description_html: `<img src="${asset}">` });
  const estimate = await make(`${proj}/estimates`, { estimate: { name: "Points", type: "points" }, estimate_points: [{ key: 1, value: "1" }] });
  const module = await id(`${proj}/modules`, { name: "Module" });
  const comment = await id(`${proj}/issues/${issue}/comments`, { comment_html: "<p>hi</p>" });
  await make(`${proj}/comments/${comment}/reactions`, { reaction: "1f680" });
  const described = (await p.call("GET", `${proj}/work-items/${issue}/description-versions`)).json;
  return {
    issue,
    described: described.results[0].id as string,
    link: await id(`${proj}/issues/${issue}/issue-links`, { url: "https://example.com" }),
    attachment: await id(`${proj}/issues/${issue}/issue-attachments`, { name: "b.txt", type: "text/plain", content: "b" }),
    board: board.id as string,
    publicComment: shown.id as string,
    asset,
    image,
    notification,
    workspace,
    pages,
    version: (await p.call("GET", `${proj}/pages/${pages}/versions`)).json[0].id as string,
    sticky: await id(`${ws}/stickies`, { name: "Sticky" }),
    apiToken: await id(`${ws}/api-tokens`, { label: "Sweep" }), // its own: the sweep deletes it, which ends its access
    intake: await id(`${proj}/intake-issues`, { issue: { name: "Intake" } }),
    cycles: await id(`${proj}/cycles`, { name: "Sprint", start_date: "2026-01-01", end_date: "2026-01-14" }),
    views: await id(`${proj}/views`, { name: "View" }),
    states: (Array.isArray(states) ? states : Object.values(states).flat())[1].id,
    labels: await id(`${proj}/issue-labels`, { name: "Bug" }),
    estimates: estimate.id as string,
    estimatePoint: estimate.points[0].id as string,
    modules: module,
    moduleLink: await id(`${proj}/modules/${module}/module-links`, { url: "https://example.com" }),
    favorite: await id(`${ws}/user-favorites`, { entity_type: "folder", name: "Folder" }),
    workspaceView: await id(`${ws}/views`, { name: "Everything" }),
    comment,
    quickLink: await id(`${ws}/quick-links`, { url: "https://example.com" }),
    invite: (await make(`${ws}/invitations`, { emails: [{ email: "new@acme.dev", role: 5 }] })).invitations[0].id as string,
    webhooks: await id(`${ws}/webhooks`, { url: "https://example.com/hook" }),
    drafts: await id(`${ws}/draft-issues`, { project_id: p.projectId, name: "Draft" }),
    exported: await id(`${ws}/export-issues`, { project: [p.projectId] }),
  };
}
type Ids = Awaited<ReturnType<typeof fixtures>>;

function fill(path: string, p: Plane, ids: Ids): string {
  const own = (name: string): string => {
    const at = path.split(`/:${name}`)[0].split("/").pop() ?? "";
    const byFolder: Record<string, string> = {
      cycles: ids.cycles, "archived-cycles": ids.cycles, modules: ids.modules, "archived-modules": ids.modules,
      pages: ids.pages, views: path.includes("/projects/") ? ids.views : ids.workspaceView, "module-links": ids.moduleLink, "user-favorites": ids.favorite, states: ids.states, "issue-labels": ids.labels, webhooks: ids.webhooks,
      "draft-issues": ids.drafts, comments: ids.comment, members: p.userId,
      versions: path.includes("/pages/") ? ids.version : ids.described, "description-versions": ids.described,
      "issue-links": ids.link, "issue-attachments": ids.attachment, attachments: ids.attachment, stickies: ids.sticky, "quick-links": ids.quickLink, invitations: ids.invite, "api-tokens": ids.apiToken, notifications: ids.notification,
      "inbox-issues": ids.intake, "intake-issues": ids.intake, "project-deploy-boards": ids.board, ":project_id": ids.asset,
    };
    return byFolder[at] ?? ids.issue;
  };
  const values: Record<string, string> = {
    slug: p.slug, project_id: p.projectId, issue_id: ids.issue, user_id: p.userId,
    member_id: p.userId, subscriber_id: p.userId, workspace_id: ids.workspace, asset_id: /\/(static|user-assets)\//.test(path) ? ids.image : ids.asset, asset_key: ids.asset,
    export_id: ids.exported, anchor: "core-public", estimate_id: ids.estimates, estimate_point_id: ids.estimatePoint, comment_id: path.startsWith("/api/public/") ? ids.publicComment : ids.comment, page_id: ids.pages,
    module_id: ids.modules, cycle_id: ids.cycles, view_id: ids.views, webhook_id: ids.webhooks, draft_id: ids.drafts,
    key: "recents", work_item_identifier: "CORE-1", reaction_code: "1f680",
  };
  return path.replace(/:([a-z_]+)/g, (_, name) => encodeURIComponent(values[name] ?? own(name)));
}

export async function sweepRoutes(p: Plane) {
  const ids = await fixtures(p);
  const failures: string[] = [];
  const all = routes();
  let guarded = 0;
  let closed = 0;
  // Signed in, in no workspace and no admin. A body the route refuses first says nothing (422).
  const outsider = await p.call("POST", "/auth/sign-up", { email: "eve@elsewhere.dev", password: randomBytes(12).toString("hex"), display_name: "Eve" }, null);
  const rules = JSON.parse(readFileSync(join(APP, "blok.json"), "utf8")).access;
  // By the path too, not only by the rule: a route of a workspace that names the wrong rule is found.
  // The one exception is an invitation, which whoever has its link reads.
  const isForSome = (r: Route) =>
    rules[r.access].node || (/:(slug|workspace_id|project_id)\b/.test(r.path) && !r.id.includes("/get-public/"));
  // Before anything is changed or removed: a refusal must come from the rule, not from a thing gone.
  for (const r of all.filter(isForSome)) {
    const body = r.method === "GET" || r.method === "DELETE" ? undefined : {};
    const stranger = await p.call(r.method, fill(r.path, p, ids), body, outsider.json.access_token);
    if (stranger.status === 403 || stranger.status === 404) closed++;
    else if (stranger.status !== 422) failures.push(`${r.method} ${r.path}: ${stranger.status} to a stranger, under the rule ${r.access} (${r.id})`);
  }
  for (const r of all) {
    const path = fill(r.path, p, ids);
    const body = r.method === "GET" || r.method === "DELETE" ? undefined : {};
    if (r.auth === "required") {
      const anonymous = await p.call(r.method, path, body, null);
      if (anonymous.status === 401) guarded++;
      else failures.push(`${r.method} ${r.path}: ${anonymous.status} without a sign-in (${r.id})`);
    }
    const res = await p.call(r.method, path, body);
    const bad = r.method === "GET" ? res.status !== 200 : res.status >= 500;
    if (bad) failures.push(`${r.method} ${r.path}: ${res.status} ${res.text.slice(0, 160)} (${r.id})`);
  }
  return { routes: all.length, guarded, closed, failures };
}
