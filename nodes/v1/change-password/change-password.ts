import { type BlokCtx, fail, getPg } from "../../../lib/plane-db/pg.ts";
import { hashPassword, verifyPassword } from "../../../lib/session/session.ts";

interface ChangeInput {
  userId: string;
  oldPassword: string;
  newPassword: string;
}

export default async function execute({ userId, oldPassword, newPassword }: ChangeInput, ctx: BlokCtx) {
  const sql = getPg(ctx);
  const [user] = await sql`SELECT password_hash FROM users WHERE id = ${userId}::uuid`;
  if (!user || !verifyPassword(oldPassword, user.password_hash)) fail("wrong_password", "Your current password is not this one.");
  if (newPassword.length < 8) fail("weak_password", "Password must be at least 8 characters.");
  await sql`UPDATE users SET password_hash = ${hashPassword(newPassword)} WHERE id = ${userId}::uuid`;
  return { changed: true };
}
