// Calls every http workflow of the app once, with real ids, and reports what broke: a 5xx, a read
// that is not a 200, or a route that requires a sign-in and answers an anonymous caller.
import { Glob } from "bun";
import { readFileSync } from "node:fs";
import { join } from "node:path";
import { APP, type Plane } from "./plane-server.ts";

interface Route {
  id: string;
  method: string;
  path: string;
  auth: string;
}

function routes(): Route[] {
  const found: Route[] = [];
  for (const file of new Glob("workflows/**/*.json").scanSync(APP)) {
    const http = JSON.parse(readFileSync(join(APP, file), "utf8")).trigger?.http;
    if (http) found.push({ id: file, method: http.method, path: http.path, auth: http.auth?.mode ?? "public" });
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
  const notification = crypto.randomUUID(); // nothing in the port creates one yet
  await p.sql`INSERT INTO notifications (id, workspace_id, receiver_id, title) VALUES (${notification}, ${workspace}, ${p.userId}, 'Hi')`;
  const board = await make(`${proj}/project-deploy-boards/`, { anchor: "core-public" });
  const shown = await make(`/api/public/anchor/core-public/issues/${issue}/comments/`, { comment_html: "<p>hi</p>" });
  const asset = await id(`/api/assets/v2/workspaces/${p.slug}/projects/${p.projectId}`, { name: "a.txt", type: "text/plain", content: "a" });
  const image = await id("/api/assets/v2/user-assets", { name: "me.png", type: "image/png", content: "a", entity_type: "USER_AVATAR" });
  await p.call("PATCH", `${proj}/issues/${issue}`, { description_html: `<img src="${asset}">` });
  return {
    issue,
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
    modules: await id(`${proj}/modules`, { name: "Module" }),
    views: await id(`${proj}/views`, { name: "View" }),
    states: (Array.isArray(states) ? states : Object.values(states).flat())[1].id,
    labels: await id(`${proj}/issue-labels`, { name: "Bug" }),
    estimates: await id(`${proj}/project-estimates`, { estimate: { name: "Points", type: "points" }, estimate_points: [{ key: 1, value: "1" }] }),
    comment: await id(`${proj}/issues/${issue}/comments`, { comment_html: "<p>hi</p>" }),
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
      pages: ids.pages, views: ids.views, states: ids.states, "issue-labels": ids.labels, webhooks: ids.webhooks,
      "draft-issues": ids.drafts, comments: ids.comment, members: p.userId,
      versions: ids.version, stickies: ids.sticky, "api-tokens": ids.apiToken, notifications: ids.notification,
      "inbox-issues": ids.intake, "intake-issues": ids.intake, "project-deploy-boards": ids.board, ":project_id": ids.asset,
    };
    return byFolder[at] ?? ids.issue;
  };
  const values: Record<string, string> = {
    slug: p.slug, project_id: p.projectId, issue_id: ids.issue, work_item_id: ids.issue, user_id: p.userId,
    member_id: p.userId, subscriber_id: p.userId, workspace_id: ids.workspace, asset_id: /\/(static|user-assets)\//.test(path) ? ids.image : ids.asset, asset_key: ids.asset,
    export_id: ids.exported, anchor: "core-public", estimate_id: ids.estimates, comment_id: path.startsWith("/api/public/") ? ids.publicComment : ids.comment, page_id: ids.pages,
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
  return { routes: all.length, guarded, failures };
}
