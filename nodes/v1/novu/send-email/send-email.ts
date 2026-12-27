// novu/send-email@1: hands one e-mail to Novu and waits to see what became of it. Novu does not drop a second event with
// the same transactionId, it sends it again: so the node asks for its key first, hands over only what Novu does not
// know, and from then on only asks.
import { randomUUID } from "node:crypto";

type Input = { workflow: string; name?: string; to: string; subscriberId?: string; subject: string; html?: string; text?: string; replyTo?: string; key?: string; waitMs?: number };
type Ctx = { stepKey?: string | null; stepStarts?: number | null; connections?: { novu?: { apiKey?: string; apiBase?: string } } };
type Output = { status: "sent" | "accepted" | "skipped" | "maybe_sent"; key: string; messageId?: string; why?: string };
type Job = { type: string; status: string; executionDetails?: { detail?: string; raw?: string | null }[] };
type Seen = { state: "unknown" | "open" | "sent" | "skipped"; messageId?: string } | { state: "failed"; why: string; maybe: boolean };

const TIMEOUT_MS = 10_000;
const WAIT_MS = 15_000;
const EACH_MS = 500;
// How long an event that was handed over takes at most to be seen.
const APPEARS_MS = 5_000;

// "(retry after N s)" in a rate_limited message also goes to BLOK as retryAfterMs: the run tries again only after it.
const waitOf = (code: string, message: string) => {
  const s = code === "rate_limited" ? Number(/retry after (\d+(?:\.\d+)?) s\b/.exec(message)?.[1]) : 0;
  return s > 0 ? { retryAfterMs: Math.ceil(s * 1000) } : {};
};
const fail = (code: string, message: string) => Object.assign(new Error(message), { code, ...waitOf(code, message) });

const codeFor = (status: number) =>
  status === 401 ? "unauthorized"
  : status === 402 ? "quota_exceeded"
  : status === 403 ? "forbidden"
  : status === 404 ? "not_found"
  : status === 429 ? "rate_limited"
  : status >= 500 || status === 408 ? "upstream_unavailable"
  : "invalid_input";

// What surely never left this machine.
const NOT_REACHED = new Set(["ConnectionRefused", "ECONNREFUSED", "ENOTFOUND", "EAI_AGAIN", "FailedToOpenSocket"]);

type Call = (method: string, path: string, json?: unknown) => Promise<any>;

function caller(ctx: Ctx): Call {
  const conn = ctx.connections?.novu;
  if (!conn?.apiKey) throw fail("unauthorized", "the novu connection has no apiKey field: nothing was sent");
  const base = (conn.apiBase || "https://api.novu.co").replace(/\/+$/, "");
  return async (method, path, json) => {
    let res: Response;
    let body: any;
    try {
      res = await fetch(`${base}${path}`, {
        method,
        redirect: "manual", // the key would go along
        headers: { authorization: `ApiKey ${conn.apiKey}`, accept: "application/json", ...(json === undefined ? {} : { "content-type": "application/json" }) },
        body: json === undefined ? undefined : JSON.stringify(json),
        signal: AbortSignal.timeout(TIMEOUT_MS),
      });
      body = await res.json().catch(() => null);
    } catch (e: any) {
      const why = e?.name === "TimeoutError" ? `no answer in ${TIMEOUT_MS / 1000} s` : (e?.code ?? e?.name);
      throw Object.assign(fail("upstream_unavailable", `Novu did not answer (${why})`), { lost: !NOT_REACHED.has(e?.code) });
    }
    const said = typeof body?.message === "string" ? body.message.slice(0, 200) : `HTTP ${res.status}`;
    if (res.status === 429) throw fail("rate_limited", `Novu: ${said} (retry after ${res.headers.get("retry-after") ?? "?"} s)`);
    if (res.status >= 500) throw Object.assign(fail("upstream_unavailable", `Novu: ${said}`), { lost: true });
    if (res.status >= 300) throw fail(codeFor(res.status), `Novu: ${said}`);
    // Novu's page, not its API, answers an address the API does not have.
    if (!body || typeof body !== "object") throw fail("not_found", "this address does not answer as Novu's API");
    return body.data;
  };
}

const escaped = (text: string) => text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");

/** A plain text as the HTML of a letter: its lines stay, its addresses are links. */
const page = (text: string) =>
  `<div style="font-family:-apple-system,'Segoe UI',Roboto,Helvetica,Arial,sans-serif;font-size:15px;line-height:1.5">${escaped(text)
    .replace(/https?:\/\/[^\s<]*[^\s<.,;:!?)]/g, (url) => `<a href="${url}">${url}</a>`)
    .replaceAll("\n", "<br>\n")}</div>`;

/** Novu runs the `{{ }}` and `{% %}` it finds in a value put into the HTML: written this way they are only text. */
const inert = (html: string) => html.replace(/\{(?=[{%])/g, "&#123;");

/** Makes the workflow of this kind of e-mail. From then on its text and its steps are changed in Novu. */
async function makeWorkflow(call: Call, input: Input) {
  const made = await call("POST", "/v2/workflows", {
    name: input.name ?? input.workflow,
    workflowId: input.workflow,
    // Nobody turns it off for themself, as with an e-mail the app sends.
    preferences: { user: null, workflow: { all: { enabled: true, readOnly: true }, channels: {} } },
    steps: [{ type: "email", name: "Email", controlValues: { subject: "{{payload.subject}}", editorType: "html", body: "{{payload.html}}" } }],
  });
  // Two first e-mails at once: Novu gives the second workflow a name of its own.
  if (made?.workflowId && made.workflowId !== input.workflow) await call("DELETE", `/v2/workflows/${encodeURIComponent(made.workflowId)}`).catch(() => null);
}

async function handOver(call: Call, input: Input, key: string) {
  const event = {
    name: input.workflow,
    to: { subscriberId: input.subscriberId ?? input.to, email: input.to },
    transactionId: key,
    payload: { subject: input.subject, html: inert(input.html || page(input.text ?? "")), text: input.text ?? "" },
    ...(input.replyTo ? { overrides: { email: { replyTo: input.replyTo } } } : {}),
  };
  const done = await call("POST", "/v1/events/trigger", event).catch(async (e) => {
    if (!/workflow_not_found/.test(e.message)) throw e;
    // Refused because another one is making it: the event says whether it is there.
    const refused = await makeWorkflow(call, input).catch((e) => e);
    return call("POST", "/v1/events/trigger", event).catch((e) => Promise.reject(refused && /workflow_not_found/.test(e.message) ? refused : e));
  });
  if (done?.status !== "processed") throw fail("provider_rejected", `Novu did not take the event: ${done?.status ?? "no status"}`);
}

const parsed = (raw: unknown): any => {
  try {
    return JSON.parse(String(raw));
  } catch {
    return null;
  }
};

/** What became of the event with this key. */
async function look(call: Call, key: string): Promise<Seen> {
  const found = (await call("GET", `/v1/notifications?transactionId=${encodeURIComponent(key)}`))?.[0];
  if (!found) return { state: "unknown" };
  const jobs: Job[] = found.jobs ?? [];
  const mails = jobs.filter((j) => j.type === "email");
  const sent = mails.find((j) => j.status === "completed");
  if (sent) {
    const messageId = sent.executionDetails?.map((d) => parsed(d.raw)?.id).findLast((id) => typeof id === "string");
    return { state: "sent", ...(messageId ? { messageId } : {}) };
  }
  if (!jobs.length || jobs.some((j) => ["pending", "queued", "running", "delayed"].includes(j.status))) return { state: "open" };
  const failed = mails.find((j) => j.status === "failed");
  if (!failed) return { state: "skipped" };
  const last = failed.executionDetails?.at(-1);
  const said = String(parsed(last?.raw)?.message ?? last?.detail ?? "").slice(0, 200);
  const reached = failed.executionDetails?.some((d) => /provider was selected|Message created/.test(d.detail ?? "")) ?? false;
  const refused = /provider error/i.test(last?.detail ?? "") && !/in time|time[d ]*out|may have been sent|abort|socket|reset/i.test(said);
  return { state: "failed", why: said || "it failed", maybe: reached && !refused };
}

const pause = (ms: number) => new Promise((r) => setTimeout(r, ms));

export default async function execute(input: Input, ctx: Ctx): Promise<Output> {
  if (!input.html && !input.text) throw fail("invalid_input", "give the e-mail its html or its text: nothing was sent");
  const call = caller(ctx);
  const key = input.key ?? ctx.stepKey ?? randomUUID();
  // Another start of this step may have handed it over.
  const again = (ctx.stepStarts ?? 1) > 1;

  let seen: Seen;
  try {
    seen = await look(call, key);
    for (const until = Date.now() + APPEARS_MS; again && seen.state === "unknown" && Date.now() < until; ) {
      await pause(EACH_MS);
      seen = await look(call, key);
    }
  } catch (e: any) {
    if (again && e.code === "upstream_unavailable") throw fail("timeout", `${e.message}: an earlier start may have handed the e-mail over`);
    throw e;
  }

  if (seen.state === "unknown") {
    try {
      await handOver(call, input, key);
    } catch (e: any) {
      // Refused before it got there: nothing was sent. Otherwise Novu may have it: it is asked about, below.
      if (!e.lost) throw e;
    }
  }

  const start = Date.now();
  const until = start + (input.waitMs ?? WAIT_MS);
  let known = seen.state !== "unknown";
  while (seen.state === "unknown" || seen.state === "open") {
    if (known ? Date.now() >= until : Date.now() >= start + APPEARS_MS) break;
    await pause(EACH_MS);
    seen = await look(call, key).catch((e) => (e.code === "upstream_unavailable" || e.code === "rate_limited" ? { state: "unknown" as const } : Promise.reject(e)));
    known ||= seen.state !== "unknown";
  }

  if (seen.state === "sent") return { status: "sent", key, ...(seen.messageId ? { messageId: seen.messageId } : {}) };
  if (seen.state === "skipped") return { status: "skipped", key };
  if (seen.state === "failed") {
    if (seen.maybe) return { status: "maybe_sent", key, why: seen.why };
    throw fail("provider_rejected", `Novu: ${seen.why}. The e-mail was not sent`);
  }
  if (!known) throw fail("timeout", "Novu did not say whether it has the e-mail: it may send it");
  return { status: "accepted", key };
}
