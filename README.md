# Plane on BLOK 3

[Plane](https://github.com/makeplane/plane), the open source project tracker, with its backend
rewritten on [BLOK 3](https://github.com/well-prado/blok). The screens are Plane's own web app, built
from its source, and BLOK workflows answer their requests. It runs in two containers, the app and
Postgres, where the official install runs twelve.

**It is not finished:** about a quarter of the official API's calls that the web app makes have no
route here yet, so some buttons end in an error. [What is missing](#what-is-missing) lists them.

![A project's board in Plane's web app, served by BLOK](docs/board.png)

This is a showcase of BLOK in progress, not a Plane release. It is not made, endorsed or supported by Plane
Software, Inc. To run Plane for your team, use the official one.

## What is missing

Checked on 2026-12-22 by comparing the calls in the web app's code with the routes here. The official
Community API answers 331 of them; 79 of those have no route here. Signing in, projects, attachments,
and listing, opening, creating and editing work items work. These do not, or only in part:

| Area | Missing |
|---|---|
| Comments and work items | Editing or deleting a comment, editing a link, restoring an archived item, removing a relation, deleting many items at once |
| Cycles, modules and estimates | Taking an item out, restoring an archived one, a module's links, creating and editing estimates |
| Views and favorites | Editing a view, saving how each person displays it, favorites |
| Pages | Unlocking, unarchiving, restoring a version |
| Members and workspace | Changing a role, removing a member, editing an invitation, deleting the workspace |
| Profile and home | Changing or recovering the password, quick links, stickies, sidebar and notification preferences |
| Analytics and dates | The routes answer, but with less data than the official ones |
| Public pages (Spaces) | Files in a published project |
| Webhooks and notifications | A webhook can be created but nothing is sent to it, and no change notifies anyone |
| Real time | Several people writing in the same text (Plane's `live` service) |

## Numbers

Measured on 2026-12-21 on one machine with 4 vCPUs and 16 GB, one system up at a time, each with 500
work items and then 16 signed-in clients for a minute (BLOK 3.0.0-beta.11).

| | Official Plane | Plane on BLOK 3 |
|---|---|---|
| Containers | 12 | 2 |
| Memory at rest | 1278 MiB | 184 MiB |
| Peak memory under load | 1357 MiB | 336 MiB |
| Memory at rest, without Postgres | 1208 MiB | 77 MiB |
| Requests answered per second | 11 | 124 |
| Latency p50 / p95 / p99 | 1454 / 1934 / 2049 ms | 100 / 271 / 326 ms |

No request failed on either side. Read them with this in mind:

- **They hold only for what was measured:** listing 100 work items, opening, editing and creating one.
  They say nothing about the parts above that do not exist yet, and finishing those may cost memory.
- **The features are not the same.** Without `live`, `space` and object storage, the official install
  still takes 953 MiB at rest, but it also does more than this port.
- **The speed lines do not compare frameworks.** The official API ran as its self-hosting file ships
  it, with one gunicorn worker. More workers answer more requests and take more memory.

The [method and the scripts](https://github.com/well-prado/blok/blob/main/docs/benchmarks/plane-ram.md)
are in BLOK's repository.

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

## How it is made

| Folder | What is in it |
|---|---|
| `workflows/v1/` | One JSON file per route: who may call it, its steps and its answer |
| `queries/` | The SQL those steps run |
| `nodes/v1/` | The few steps that need code: sign-up, sign-in, access rules, attachments |
| `migrations/` | The database, applied in order when the app starts |
| `front/` | The commit of Plane the web app is built from, and our patch that turns Spaces into static files |

A route is a few steps between a request and a result. For example,
[`workflows/v1/tokens/user-create`](workflows/v1/tokens/user-create/user-create.json) makes a personal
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

`tests/full_plane_e2e.test.ts` calls every HTTP route that exists once: none may answer with a server error, and
none that needs a sign-in may answer without one. `tests/browser.mjs` signs in and adds a work item in
Chromium, against the containers above.

## License

[AGPL-3.0](LICENSE), like Plane, which this is derived from: the web app is Plane's, copyright (c)
2023-present Plane Software, Inc. and contributors, changed only by [`front/patches/`](front/patches),
and the API follows Plane's. If you serve a changed copy to others, the license asks you to offer them
its source. "Plane" is a name of Plane Software, Inc.
