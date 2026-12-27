# Plane on BLOK 3

[Plane](https://github.com/makeplane/plane), the open source project tracker, with its backend
rewritten on [BLOK 3](https://github.com/well-prado/blok). The screens are Plane's own web app, built
from its source; every request they make is answered by a BLOK workflow. It runs in two containers,
the app and Postgres, where the official install runs twelve.

![A project's board in Plane's web app, served by BLOK](docs/board.png)

This is a showcase of BLOK, not a Plane release. It is not made, endorsed or supported by Plane
Software, Inc. To run Plane for your team, use the official one.

## Numbers

Measured on 2026-12-23 on one machine with 4 vCPUs and 16 GB, one system up at a time, each with 500
work items and then 16 signed-in clients for a minute (BLOK 3.0.0-beta.21). The official API ran with
its default of one gunicorn worker, and with the 4 and 9 that 4 CPUs call for.

| | Official, 1 worker | Official, 4 workers | Official, 9 workers | Plane on BLOK 3 |
|---|---|---|---|---|
| Containers | 12 | 12 | 12 | 2 |
| Memory at rest (MiB) | 1453 | 1406 | 1719 | 291 |
| Requests per second | 14 | 24 | 27 | 128 |
| Latency p50 (ms) | 1160 | 700 | 581 | 108 |
| Latency p95 (ms) | 1537 | 1304 | 970 | 276 |

No request failed on either side. The two do not do exactly the same ([what is different](#what-is-different)),
and this compares two systems, not two languages. The
[whole comparison](https://github.com/well-prado/blok/blob/main/docs/benchmarks/plane-ram.md), with the
code sizes and what it does not say, is in BLOK's repository, and one command repeats it:

```bash
git clone https://github.com/well-prado/blok && blok/bench/plane-ram/run.sh
```

## Run it

You need Docker with Compose. The first build compiles Plane's web app from source, which takes a few
minutes.

```bash
echo "BLOK_JWT_SECRET=$(openssl rand -hex 32)" > .env
docker compose up --build
```

Open http://localhost:8080 and sign up. The first account becomes the admin of the instance; after it,
only invited emails can sign up, until you open sign-up in God Mode (http://localhost:8080/god-mode/).

`compose.yml` listens on this machine only and its database password is a default. Before you put it
on a network, set `POSTGRES_PASSWORD` in `.env` and serve it over HTTPS.

## What is different

The answers were compared with the official API's, call by call. What stays different on purpose or is
not here:

- Sign-in is by password only, never by an emailed code. Email (a new password, invitations, mentions, assignments) goes through Resend, once the
  `mail` connection has `apiKey`, `from` and `url`; without it an invitation is a link you copy.
- An API token asked never to expire ends after a year, the longest BLOK signs, and says the date.
- A new project starts with cycles, modules, views, pages and intake turned on, and no demo project is made.
- Google, GitHub, GitLab and Gitea sign-in, and what Plane sells in its paid plans, are not here.

## How it is made

| Folder | What is in it |
|---|---|
| `blok.json` `access` | Who may use a route, by name: 14 rules, and every route names one. A route that names none does not load |
| `workflows/v1/` | One JSON file per behaviour, named `<resource>/<verb>`: who may call it, its steps and its answer |
| `schemas/` | The bodies that several routes accept |
| `queries/` | The SQL those steps run |
| `nodes/v1/` | The few steps that need code: sign-up, sign-in, access rules, attachments |
| `migrations/` | The database, applied in order when the app starts |
| `front/` | The commit of Plane the web app is built from, and our patches: Spaces as static files, pages edited together through BLOK |

A route is a few steps between a request and a result. For example,
[`workflows/v1/user-api-tokens/create`](workflows/v1/user-api-tokens/create/create.json) makes a personal
API token. `blokctl check` checks every workflow against the contracts of the steps it calls, and
types the rows of each query on the migrated database.

Attachments go to Postgres, or to any S3-compatible storage once you add a connection for it.

## Tests

Each file starts the app on a fresh database of its own and creates its data through the API. They
need [`blokctl`](https://github.com/well-prado/blok) and [Bun](https://bun.sh), and a Postgres where
they may create databases:

```bash
export PLANE_TEST_PG=postgres://postgres@127.0.0.1:5432/postgres
sh tests/run.sh
```

`tests/full_plane_e2e.test.ts` calls every HTTP route once: none may answer with a server error, and
none that needs a sign-in may answer without one. `tests/browser.mjs` signs in and adds a work item in
Chromium, against the containers above.

## License

[AGPL-3.0](LICENSE), like Plane, which this is derived from: the web app is Plane's, copyright (c)
2023-present Plane Software, Inc. and contributors, changed only by [`front/patches/`](front/patches),
and the API follows Plane's. If you serve a changed copy to others, the license asks you to offer them
its source. "Plane" is a name of Plane Software, Inc.
