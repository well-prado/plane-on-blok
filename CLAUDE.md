# CLAUDE.md — Blok 3 Quick Reference

Read `AGENTS.md` in this project root for full node/workflow rules and the built-in modular block catalog.

## Core Commands

```bash
blokctl runtime list                                     # Check installed host runtimes
blokctl blocks list                                      # See all 12 ready-made modular blocks
blokctl add block @blok/<auth|billing|notifications|storage|queue|mail|webhooks|teams> --db <adapter>
blokctl install @blok/stripe --require-provenance        # Install Layer 1 WASI 0.2 package
blokctl catalog search <words>                           # Find a ready connector (Slack, Stripe, MongoDB, OpenAI, ...)
blokctl node search <words> && blokctl node add <id>     # Find and add one tested catalog node before writing your own
blokctl node publish <id> --to <catalog checkout>        # Share one of your nodes as a catalog pack
blokctl add connector <name>[@version]                   # Eject its tested nodes into nodes/, pinned in blok.lock
blokctl add recipe <name>                                # Eject a whole feature (workflows, queries, migrations) and what it needs
blokctl blueprints list && blokctl new <app> --blueprint <name>  # A whole system (api, saas, internal-tool, event-pipeline): blocks, CRUD resources, page app, obs, deploy
blokctl runtime add <lang> --endpoint http://127.0.0.1:<port>  # Optional: connect a remote Blok gRPC sidecar
blokctl new node <domain/name@1> --runtime <nodejs|bun|python3|go|rust|java|kotlin|csharp|php|ruby|elixir|swift|dart>
blokctl test [<node id or path>...] [--json]             # Run every node's own <name>.test.json
blokctl test --junit out/junit.xml                       # Also each workflow's <wf>.test.json (request -> status/body/rows through the router); JUnit for CI
blokctl test --properties [--seed N] [--cases N]       # Check contract "properties" on generated inputs; a breaking input is shrunk (ADR 0040)
blokctl test --faults <workflow id> --input '{"body":{..}}' [--auth <subject>]  # Run one workflow under every fault (crash before/after each step with effects, a step or undo delivered twice, a lost lease, a failure) on its real nodes; fails if a run did not end once or ran a step twice
blokctl test --db postgres://user@host/db                # Benches on Postgres (also `prove --db`, or BLOK_TEST_DATABASE_URL): a fresh database per file, migrated, dropped after; for Postgres-only migrations
blokctl prove [<node>...] [--update]                    # Check a node's Lean proof (contract "proof", spec in its proofs/): no hole, no axiom of its own, properties hold; receipt in blok.lock (ADR 0043)
blokctl new workflow <name|group/name> --method POST --path /<route> --node <domain/name@1>
blokctl connection add <provider> --name <alias> --field key=val
blokctl check && blokctl doctor
blokctl upgrade --check   # A newer BLOK release, what it changes here and what to do
blokctl doctor --reuse [--json]                          # Reuse lint: custom nodes a built-in, block or catalog node already covers
blokctl dev --port 3000                                  # Local dev + Studio (/__blok) + SQLite
blokctl serve --port 8080                                # Production/Serverless (BLOK_JWT_SECRET, DATABASE_URL, SIGTERM)
blokctl migrate new <name> && blokctl migrate up|status  # App tables in migrations/NNNN_<name>.sql
blokctl deps add <node id> <package>[@version] && blokctl deps lock|ls  # Go/Rust/Ruby/PHP/Java/Kotlin/Elixir/C#/Dart/Swift packages: uses.packages in the contract, locks in locks/<lang>/ (ADR 0042)
blokctl build                                            # Compile polyglot workers ahead of time
blokctl deploy init --target keda|cloudrun|fly|aws-lambda|azure # Generate Dockerfile (workers prebuilt) + scale-to-zero manifests
blokctl obs add metrics|logging|tracing|alerting|dashboards|stack [--tier lite|full]  # `obs import-grafana <file.json>`: Grafana dashboard → dashboards/<name>.json for Studio
blokctl monitor --host http://127.0.0.1:3000 [--once]     # Real-time terminal monitor
```

## Non-Negotiable Rules

- Follow the canonical `v1/` folder layout: `nodes/v1/<node>/` and `workflows/v1/<wf>/` for ≤ 20 items, or `nodes/v1/<group>/<node>/` and `workflows/v1/<group>/<wf>/` for > 20 items.
- Reuse built-in `@blok/*` blocks before creating auth, billing, storage, queue, mail, notifications, webhooks, or teams from scratch.
- Before every new node ask "does this already exist?": a built-in node (`db/query@1`, `db/write@1`, `http/request@1`, `queue/enqueue@1`, `render/template@1`, `data/map@1`), a block, `blokctl node search <words>`, or a node already in `nodes/`. A node you still write says why in its contract's `"reuse": { "checked": [..], "why": ".." }`, and `blokctl doctor --reuse` must pass.
- Keep node `output` schemas closed (`"additionalProperties": false`) and declare every business error in `"errors"`.
- A node that moves money or changes state declares at least one contract `"properties"` entry (ADR 0040), and `blokctl test --properties` must pass.
- `blokctl check` warns (`Verify:`) on workflow paths that leave an outside effect behind (`no-undo`), money routes without idempotency and `rateLimit`, waits without `timeout` and code after a `fail` (ADR 0041): give the effect an `undo`, move it after the steps that can fail, declare read-only calls as `http.read`, or accept a rule in blok.json `"verifyAllow"`.
- Read external secrets from `ctx.connections` (configured via `blokctl connection add`), never `process.env` / `os.environ`.
- Keep data in the project database through `ctx.sql` (declare `"effects": ["db"]`), never in a file inside the container: replicas and redeploys would lose it.
- `${env.NAME}` in a workflow only sees `BLOK_PUBLIC_*` variables and names listed in `blok.json` `"env": [...]`.
- Never use `${auth.*}` without `"auth": { "mode": "required" }` on the trigger.
- Always run `blokctl check`, `blokctl doctor` and `blokctl doctor --reuse` after edits.
