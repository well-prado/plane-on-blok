// The project database through ctx.sql and the user shape the web app reads.
import { randomUUID } from "node:crypto";

export const ROLE = { ADMIN: 20, MEMBER: 15, GUEST: 5 } as const;

const SECRET = 0; // a project's `network`

/** What someone is in a workspace and in one of its projects, as the tables say it. */
export interface Membership {
  role: number;
  project_role: number | null;
  network: number;
}

/**
 * The role that counts in a project, or null when it is closed to them. An admin of the workspace runs all of
 * its projects. For anyone else it is their role in the project, never above a guest's for a guest of the
 * workspace, and one they are not in opens only when it is public, and never to a guest.
 */
export function projectRole({ role, project_role, network }: Membership): number | null {
  if (role >= ROLE.ADMIN) return role;
  if (project_role !== null) return role === ROLE.GUEST ? ROLE.GUEST : project_role;
  return network === SECRET || role === ROLE.GUEST ? null : role;
}

interface Result {
  rows: Record<string, unknown>[];
  rowsAffected: number;
}

export interface Statement {
  sql: string;
  params: unknown[];
  /** Another row count rolls the whole transaction back with `sql_expect_failed`. */
  expect?: { rows: number };
}

export interface BlokCtx {
  runId?: string;
  nodeId?: string;
  connections?: Record<string, Record<string, string>>;
  sql(text: string, params?: unknown[]): Promise<Result>;
  /** One transaction. */
  sql(statements: Statement[]): Promise<Result[]>;
}

export function fail(code: string, message: string): never {
  const err = new Error(message) as Error & { code?: string };
  err.code = code;
  throw err;
}

export function newId(): string { return randomUUID(); }

/** `timestamptz` arrives from the host as `2026-12-17T12:34:56.789012+00:00`; Plane's clients read `...789Z`. */
const HOST_TIMESTAMP = /^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(\.\d+)?\+00:00$/;
const TIMESTAMP_COLUMN = /(_at|_time|^date_joined)$/;

function isoTimestamps(row: Record<string, unknown>): Record<string, unknown> {
  for (const [column, value] of Object.entries(row)) {
    if (typeof value === "string" && TIMESTAMP_COLUMN.test(column) && HOST_TIMESTAMP.test(value)) {
      row[column] = new Date(value).toISOString();
    }
  }
  return row;
}

/**
 * A statement as a tagged template: each `${value}` becomes a `$n` parameter of `ctx.sql` (ADR 0020).
 * The host sends strings as `text` and integers as `bigint`: a value for a column of another type
 * carries its cast (`${id}::uuid`).
 */
export function statement(strings: TemplateStringsArray, ...values: unknown[]): Statement {
  return { sql: strings.reduce((sql, part, n) => `${sql}$${n}${part}`), params: values.map((value) => value ?? null) };
}

/** Runs one such statement on the project database and returns its rows. */
export function getPg(ctx: BlokCtx) {
  return async (strings: TemplateStringsArray, ...values: unknown[]): Promise<any[]> => {
    const { sql, params } = statement(strings, ...values);
    return (await ctx.sql(sql, params)).rows.map(isoTimestamps);
  };
}

/** Runs them in one transaction and returns the first one's row. */
export async function writeAll(ctx: BlokCtx, ...statements: Statement[]): Promise<any> {
  const [first] = await ctx.sql(statements);
  return isoTimestamps(first.rows[0]);
}

export function fmtUser(u: any) {
  return {
    id: u.id,
    avatar: u.avatar || "",
    cover_image: u.cover_image ?? null,
    avatar_url: u.avatar || null,
    cover_image_url: u.cover_image ?? null,
    date_joined: u.date_joined,
    display_name: u.display_name || u.email.split("@")[0],
    email: u.email,
    first_name: u.first_name || "",
    last_name: u.last_name || "",
    is_active: Boolean(u.is_active),
    is_bot: Boolean(u.is_bot),
    is_email_verified: Boolean(u.is_email_verified),
    user_timezone: u.user_timezone || "UTC",
    username: u.username,
    is_password_autoset: false,
    last_login_medium: u.last_login_medium || "email",
    last_login_time: u.last_login_time,
  };
}
