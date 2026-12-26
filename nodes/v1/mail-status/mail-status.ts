import type { BlokCtx } from "../../../lib/plane-db/pg.ts";

export default async function execute(_input: object, ctx: BlokCtx) {
  const { apiKey, from, url = "" } = ctx.connections?.mail ?? {};
  const base = /^https?:\/\/[^\s/?#]+/.exec(url)?.[0] ?? null;
  const ready = Boolean(apiKey && from && base);
  return { ready, url: ready ? base : null };
}
