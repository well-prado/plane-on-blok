// Uses the app as a person would, in Chromium: signs in on Plane's own screen, opens a project
// and adds a work item. Screens go to screens/. The data comes from the API.
//   PLANE_BASE=http://127.0.0.1:8080 node tests/browser.mjs     (npm install --no-save playwright)
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { mkdirSync } from "node:fs";
import { createRequire } from "node:module";

const { chromium } = createRequire(import.meta.url)("playwright");
const BASE = process.env.PLANE_BASE || "http://127.0.0.1:8080";
const SCREENS = new URL("../screens/", import.meta.url).pathname;
mkdirSync(SCREENS, { recursive: true });

let token = "";
async function call(method, path, body) {
  const r = await fetch(BASE + path, {
    method,
    headers: { "content-type": "application/json", accept: "application/json", ...(token && { "X-API-Key": token }) },
    body: body && JSON.stringify(body),
  });
  const text = await r.text();
  assert.ok(r.ok, `${method} ${path}: ${r.status} ${text.slice(0, 300)}`);
  return text ? JSON.parse(text) : null;
}

const email = "ada@example.com";
const password = randomBytes(12).toString("hex");
token = (await call("POST", "/auth/sign-up", { email, password, display_name: "Ada" })).access_token;
await call("POST", "/api/workspaces", { slug: "acme", name: "Acme" });
const project = await call("POST", "/api/workspaces/acme/projects", { identifier: "ROCK", name: "Rocket" });
const P = `/api/workspaces/acme/projects/${project.id}`;
const states = Object.fromEntries((await call("GET", `${P}/states/`)).map((s) => [s.group, s.id]));
const items = [
  ["Wire the staging separation switch", "started", "urgent"],
  ["Fuel pump test at full load", "started", "high"],
  ["Paint the nose cone", "unstarted", "low"],
  ["Write the launch checklist", "unstarted", "medium"],
  ["Order spare gaskets", "backlog", "low"],
  ["Telemetry drops packets above 10 km", "backlog", "high"],
  ["Pick the launch site", "completed", "medium"],
  ["Hire a flight director", "completed", "high"],
];
for (const [name, group, priority] of items) await call("POST", `${P}/issues`, { name, priority, state_id: states[group] });
await call("PATCH", "/api/users/me/onboard/", { is_onboarded: true });
await call("PATCH", "/api/users/me/tour-completed/", { is_tour_completed: true });

const browser = await chromium.launch();
try {
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 2 });
  const failures = [];
  page.on("response", (r) => r.status() >= 500 && failures.push(`${r.status()} ${r.url()}`));
  // Plane's static shell is not the first screen its web app draws, so React says it hydrated another (#418).
  page.on("pageerror", (e) => String(e).includes("React error #418") || failures.push(String(e)));

  await page.goto(BASE);
  await page.locator("#email").fill(email);
  await page.screenshot({ path: `${SCREENS}sign-in.png` });
  await page.getByRole("button", { name: "Continue", exact: true }).click();
  await page.locator("input[type=password]").fill(password);
  await page.getByRole("button", { name: /go to workspace|continue|sign in/i }).last().click();
  await page.waitForURL(/\/acme/);

  await page.goto(`${BASE}/acme/projects/${project.id}/issues/`);
  for (const [name] of items) await page.getByText(name).first().waitFor();
  await page.screenshot({ path: `${SCREENS}board.png` });

  const added = "Book the recovery ship";
  await page.getByRole("button", { name: /add work item/i }).first().click();
  await page.getByPlaceholder("Title").fill(added);
  await page.getByRole("button", { name: "Save", exact: true }).click();
  await page.getByText(added).first().waitFor();
  await page.waitForFunction(() => !document.querySelector("[name=name]"));
  await page.reload();
  await page.getByText(added).first().waitFor();

  assert.deepEqual(failures, []);
  console.log("sign in, board and a new work item: ok");
} finally {
  await browser.close();
}
