import { createHmac, randomBytes, scryptSync, timingSafeEqual } from "node:crypto";
import { type BlokCtx, fail, fmtUser, newId } from "../plane-db/pg.ts";

const WEEK = 604800;

export interface SignForm {
  email?: string;
  password?: string;
  nextPath?: string;
  /** The app a form signs in to, when it is not the web app: it goes back there. */
  base?: "/spaces";
  accept?: string;
}

export function hashPassword(password: string): string {
  const salt = randomBytes(16).toString("hex");
  return `scrypt$${salt}$${scryptSync(password, salt, 32).toString("hex")}`;
}

export function verifyPassword(password: string, stored: string): boolean {
  const parts = stored.split("$");
  if (parts.length !== 3 || parts[0] !== "scrypt") return false;
  const expected = Buffer.from(parts[2], "hex");
  const actual = scryptSync(password, parts[1], 32);
  return expected.length === actual.length && timingSafeEqual(expected, actual);
}

export const cleanEmail = (email?: string) => (email ?? "").trim().toLowerCase();

/** Only a path on this site: `//evil.com`, `/\evil.com`, `/<tab>/evil.com` or `https://...` would send the user elsewhere. */
export function safeNext(next = ""): string {
  return /^\/([^/\\\p{Cc}]\P{Cc}*)?$/u.test(next) ? next : "/";
}

function redirect(form: SignForm, path: string, cookies: string[] = []) {
  return {
    status: 302,
    headers: { location: `${form.base ?? ""}${path}`, ...(cookies.length ? { "set-cookie": cookies } : {}) },
    data: null,
  };
}

/** An API client gets the error; a browser's form post gets its sign-in page back, with the EAuthenticationErrorCodes it shows. */
export function refuse(form: SignForm, code: string, message: string, shown: string) {
  if (!form.accept?.includes("text/html")) fail(code, message);
  return redirect(form, `/?${new URLSearchParams({ error_code: shown, email: cleanEmail(form.email), next_path: safeNext(form.nextPath) })}`);
}

/** A session to be: the row a sign-in saves in user_sessions, so that a new password can end it. */
export function newSession() {
  const exp = Math.floor(Date.now() / 1000) + WEEK;
  return { id: newId(), exp, expiresAt: new Date(exp * 1000).toISOString() };
}

type Session = ReturnType<typeof newSession>;

function sessionToken(ctx: BlokCtx, user: any, { id, exp }: Session): string {
  const part = (value: unknown) => Buffer.from(JSON.stringify(value)).toString("base64url");
  const signed = `${part({ alg: "HS256", typ: "JWT" })}.${part({ sub: user.id, email: user.email, jti: id, exp })}`;
  return `${signed}.${createHmac("sha256", ctx.connections!.jwt.secret).update(signed).digest("base64url")}`;
}

/** Signs `user` in with a saved `session`: `status` with the token for an API client, back to `nextPath` for a browser. */
export function openSession(ctx: BlokCtx, form: SignForm, user: any, session: Session, status: number) {
  const token = sessionToken(ctx, user, session);
  const cookies = [
    `csrftoken=${randomBytes(24).toString("hex")}; Secure; Max-Age=31449600; Path=/; SameSite=Lax`,
    `session-id=${token}; HttpOnly; Secure; Max-Age=${WEEK}; Path=/; SameSite=Lax`,
  ];
  if (!form.accept?.includes("application/json")) return redirect(form, safeNext(form.nextPath), cookies);
  return { status, headers: { "set-cookie": cookies }, data: { access_token: token, user: fmtUser(user) } };
}
