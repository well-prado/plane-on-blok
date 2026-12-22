import { base64, editablePage, type LivePage } from "../../../lib/live/page.ts";
import { type BlokCtx, getPg } from "../../../lib/plane-db/pg.ts";

interface AppendInput extends LivePage {
  update: string;
  htmlRev?: number | null;
  nameRev?: number | null;
}

export default async function execute(input: AppendInput, ctx: BlokCtx) {
  const update = base64(input.update);
  const page = await editablePage(ctx, input);
  const [kept] = await getPg(ctx)`
    SELECT accepted, seq FROM page_live_append(${page}::uuid, ${input.actorId}::uuid, decode(${update}, 'base64'),
      ${input.htmlRev}::bigint, ${input.nameRev}::bigint)`;
  return { accepted: kept.accepted, seq: kept.seq };
}
