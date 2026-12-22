import { type BlokCtx, getPg } from "../../../lib/plane-db/pg.ts";
import { type SignForm, cleanEmail, openSession, refuse, verifyPassword } from "../../../lib/session/session.ts";

export default async function execute(input: SignForm, ctx: BlokCtx) {
  const sql = getPg(ctx);
  const [user] = await sql`SELECT * FROM users WHERE email = ${cleanEmail(input.email)}`;
  if (!user || !verifyPassword(input.password ?? "", user.password_hash)) {
    return refuse(input, "invalid_credentials", "Invalid email or password.", "5065");
  }
  const answer = openSession(ctx, input, user, 200);
  await sql`UPDATE users SET last_login_time = NOW(), is_active = TRUE WHERE id = ${user.id}::uuid`;
  return answer;
}
