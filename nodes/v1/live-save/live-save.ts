import { base64, editablePage, type LivePage } from "../../../lib/live/page.ts";
import { type BlokCtx, getPg } from "../../../lib/plane-db/pg.ts";

interface SaveInput extends LivePage {
  upto: number;
  document: string;
  html: string;
  name: string;
}

export default async function execute(input: SaveInput, ctx: BlokCtx) {
  const document = base64(input.document);
  const page = await editablePage(ctx, input);
  const [{ saved }] = await getPg(ctx)`
    SELECT page_live_save(${page}::uuid, ${input.actorId}::uuid, ${input.upto}::bigint, decode(${document}, 'base64'),
      ${input.html}, ${input.name}) AS saved`;
  return { saved };
}
