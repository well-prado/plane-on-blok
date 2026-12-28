# Plane on BLOK 3, one container: the BLOK app (Plane's API, ported) serves Plane's own web app at /,
# its admin (God Mode) at /god-mode/ and its public pages (Spaces) at /spaces/ from public/, built here
# from Plane's source at the commit in front/PLANE_COMMIT with our patches (front/patches/*.patch).
ARG BLOKCTL_IMAGE=ghcr.io/well-prado/blokctl:3.0.0-beta.47
FROM ${BLOKCTL_IMAGE} AS blok-bin

FROM node:22-bookworm AS front
ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends git && rm -rf /var/lib/apt/lists/*
WORKDIR /plane
COPY front/PLANE_COMMIT /tmp/PLANE_COMMIT
RUN git init -q . && git remote add origin https://github.com/makeplane/plane.git \
 && git fetch -q --depth 1 origin "$(cat /tmp/PLANE_COMMIT)" && git checkout -q FETCH_HEAD
COPY front/patches /tmp/patches
RUN for p in /tmp/patches/*.patch; do [ -f "$p" ] || continue; git apply --whitespace=nowarn "$p"; done
RUN corepack enable pnpm && CI=true pnpm install --frozen-lockfile
ENV VITE_API_BASE_URL="" VITE_WEB_BASE_URL="" VITE_ADMIN_BASE_URL="" VITE_ADMIN_BASE_PATH=/god-mode \
    VITE_SPACE_BASE_URL="" VITE_SPACE_BASE_PATH=/spaces VITE_LIVE_BASE_URL="" VITE_LIVE_BASE_PATH=/live \
    TURBO_TELEMETRY_DISABLED=1
RUN pnpm turbo run build --filter=web --filter=admin --filter=space \
 && mkdir -p /out/god-mode /out/spaces \
 && cp -r apps/web/build/client/. /out/ \
 && cp -r apps/admin/build/client/. /out/god-mode/ \
 && cp -r apps/space/build/client/. /out/spaces/

FROM debian:trixie-slim
ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip python3 \
 && rm -rf /var/lib/apt/lists/*
ENV LANG=C.UTF-8
RUN curl -fsSL https://bun.sh/install | BUN_INSTALL=/usr/local bash
RUN useradd --create-home --uid 10001 blok && install -d -o blok -g blok /app
WORKDIR /app
# The front goes in before anything that changes between deploys. BLOK Cloud builds with the live
# image as cache (--cache-from), which holds this stage's layers only: while this COPY is a cache
# hit the whole `front` stage (~6 min) is skipped, and a layer above it that changes runs it again.
COPY --from=front --chown=blok:blok /out public
COPY --from=blok-bin /usr/local/bin/blokctl /usr/local/bin/blokctl
COPY --chown=blok:blok blok.json ./
COPY --chown=blok:blok lib lib
COPY --chown=blok:blok migrations migrations
COPY --chown=blok:blok nodes nodes
COPY --chown=blok:blok queries queries
COPY --chown=blok:blok schemas schemas
COPY --chown=blok:blok templates templates
COPY --chown=blok:blok workflows workflows
USER blok
ENV PORT=8080
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=2s --retries=3 CMD curl -fsS http://127.0.0.1:${PORT}/health || exit 1
ENTRYPOINT ["blokctl", "serve", "--host", "0.0.0.0", "--workers"]
