import { S3Client } from "bun";
import { type BlokCtx, fail } from "../plane-db/pg.ts";

/** A row whose bytes are in the bucket has this before its key in `disk_path`, and no `content`. */
const MARK = "bucket:";

/** The bucket of the `storage` connection (any S3 server; ours is `blokctl objects`), or null. */
export function openBucket(ctx: BlokCtx) {
  const c = ctx.connections?.storage;
  if (!c) return null;
  const client = new S3Client({
    endpoint: c.endpoint,
    bucket: c.bucket,
    region: c.region || "us-east-1",
    accessKeyId: c.accessKeyId,
    secretAccessKey: c.secretAccessKey,
  });
  const reach = async <T>(what: string, call: Promise<T>): Promise<T> => {
    try {
      return await call;
    } catch (err) {
      // The server's code only: a message may hold the address and the bucket.
      console.error(`attachment ${what} failed: ${(err as { code?: string }).code ?? "unknown"}`);
      return fail("upstream_unavailable", "The attachment storage does not answer. Try again.");
    }
  };
  return {
    async put(key: string, bytes: Uint8Array, type: string): Promise<string> {
      await reach("write", client.write(key, bytes, { type }));
      return MARK + key;
    },
    /** Null for a path that is not in the bucket. */
    read: async (path: string) =>
      inBucket(path) ? Buffer.from(await reach("read", client.file(path.slice(MARK.length)).arrayBuffer())) : null,
    remove: (path: string) => reach("delete", client.delete(path.slice(MARK.length))),
  };
}

export const inBucket = (path: string) => path.startsWith(MARK);
