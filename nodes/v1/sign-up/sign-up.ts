import { type BlokCtx, getPg, newId, statement, writeAll } from "../../../lib/plane-db/pg.ts";
import { type SignForm, cleanEmail, hashPassword, newSession, openSession, refuse } from "../../../lib/session/session.ts";

interface SignUpForm extends SignForm {
  firstName?: string;
  lastName?: string;
  displayName?: string;
}

export default async function execute(input: SignUpForm, ctx: BlokCtx) {
  const sql = getPg(ctx);
  const email = cleanEmail(input.email);
  const { password = "", firstName = "", lastName = "" } = input;
  if (!email.includes("@")) return refuse(input, "invalid_email", "Valid email required.", "5045");
  if (password.length < 8) return refuse(input, "weak_password", "Password must be at least 8 characters.", "5021");

  // Open to the internet: only the first account, an invited email, or every email when an
  // instance admin turned ENABLE_SIGNUP on in God Mode, may sign up. Only the first is an admin.
  const [now] = await sql`
    SELECT EXISTS (SELECT 1 FROM users WHERE email = ${email}) AS taken,
      NOT EXISTS (SELECT 1 FROM users) AS first,
      EXISTS (SELECT 1 FROM workspace_invites WHERE lower(email) = ${email}) AS invited,
      EXISTS (SELECT 1 FROM instance_configurations WHERE key = 'ENABLE_SIGNUP' AND value = '1') AS open`;
  if (now.taken) return refuse(input, "email_exists", "Email already registered.", "5030");
  if (!now.first && !now.invited && !now.open) return refuse(input, "invalid_credentials", "Sign-up is by invitation only.", "5015");

  const id = newId();
  const mailbox = email.split("@")[0];
  const displayName = (input.displayName || `${firstName} ${lastName}`).trim() || mailbox;
  const username = `${mailbox.replace(/[^a-z0-9]/gi, "")}_${id.slice(0, 6)}`;
  const session = newSession();
  const user = await writeAll(
    ctx,
    statement`
      INSERT INTO users (id, email, username, password_hash, first_name, last_name, display_name, is_instance_admin)
      VALUES (${id}::uuid, ${email}, ${username}, ${hashPassword(password)}, ${firstName || displayName.split(" ")[0]}, ${lastName}, ${displayName}, ${now.first}::boolean)
      RETURNING *`,
    statement`INSERT INTO user_profiles (id, user_id, is_onboarded) VALUES (gen_random_uuid(), ${id}::uuid, TRUE)`,
    statement`INSERT INTO user_sessions (id, user_id, expires_at) VALUES (${session.id}::uuid, ${id}::uuid, ${session.expiresAt}::timestamptz)`,
  );
  return openSession(ctx, input, user, session, 201);
}
