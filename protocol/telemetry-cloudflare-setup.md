# Telemetry reporting — Cloudflare setup (built 2026-12-07)

Receiving infrastructure for anonymous telemetry, built on Vira's Cloudflare
account while she was present for auth (none was needed — the existing
Cloudflare connection's scopes covered D1 + Workers writes). Both endpoints
are LIVE and verified end to end. Neither client sends anything yet; this
document is the contract the sending implementations are built against.

Account: `Viraxvespa@gmail.com's Account` (id `d7dc458f7fc2ba26e53340f20d9c4e9a`).
workers.dev subdomain: `viraxvespa`. Zone `viraxvespa.com` is unrelated to
these endpoints (they run on workers.dev).

## Anonymity rules (both endpoints, by design)

- The workers store **no IP address, no user agent, no headers, no
  identifiers of any kind** — only the fields in the request body below.
- Sending is **opt-in** on the client side. Nothing in this infrastructure
  changes that; the opt-in lives in the client and is part of each
  telemetry item's own work, not this setup.

## WhatDwellsBelow game telemetry (the hub's implementation target)

- **Endpoint:** `POST https://whatdwellsbelow-telemetry.viraxvespa.workers.dev/`
- **Health:** `GET https://whatdwellsbelow-telemetry.viraxvespa.workers.dev/health`
  → `{"ok":true,"service":"whatdwellsbelow-telemetry"}`
- **Request body (JSON):**
  - `kind` — required string, max 64 chars. The packet/report kind, named by
    the game's telemetry design (the packet contract's kinds; the telemetry
    decision itself is deferred to the Phase 8.3 playtester design — this
    endpoint is kind-agnostic).
  - `app_version` — optional string, max 32 chars (game version, e.g. `0.1.0`).
  - `payload` — required JSON object; serialized cap **32,768 bytes**.
  - Total body cap **40,960 bytes**.
- **Responses:** `204` stored · `400` invalid JSON / missing kind / missing
  payload · `405` non-POST · `413` oversize.
- **Storage:** D1 database `whatdwellsbelow-telemetry`
  (uuid `72c268cf-0668-40fd-a54a-7ead31e60904`), table `packets`:
  `id` INTEGER PK AUTOINCREMENT, `received_at` TEXT default `datetime('now')`
  (UTC), `kind` TEXT, `app_version` TEXT, `payload` TEXT (the JSON, verbatim).
  Indexes on `received_at` and `kind`.
- **Client guidance for the implementation phase:** batch reports rather
  than one POST per packet where the design allows; treat any non-204 as
  fire-and-forget failure (drop, never retry-loop, never block gameplay on
  telemetry); respect the caps — oversize payloads are refused, not
  truncated.

## DepthDriver telemetry (for contrast; DD-side item, not the hub's)

- **Endpoint:** `POST https://depthdriver-telemetry.viraxvespa.workers.dev/`
- **Health:** `GET .../health` → `{"ok":true,"service":"depthdriver-telemetry"}`
- **Body:** `event` (required, ≤64 chars), `app_version` (optional, ≤32),
  `props` (optional object, ≤4,096 bytes serialized); body cap 8,192 bytes.
  Same response codes.
- **Storage:** D1 database `depthdriver-telemetry`
  (uuid `98b869eb-eebb-4edb-a7bb-48418081365c`), table `events`
  (`id`, `received_at`, `event`, `app_version`, `props`).

## Reading data back

Through the Cloudflare connector (`/opt/hatch/bin/cloudflare execute`, an
async arrow function using `cloudflare.request`), query the D1 database:

    POST /accounts/{account_id}/d1/database/{db_uuid}/query
    body: {"sql": "SELECT ... FROM packets ORDER BY id DESC LIMIT 100"}

## Verification evidence (2026-12-07)

Both endpoints: health answered; a marked `setup-check` POST returned 204;
the row was read back from D1 intact (DD events id 1 at 22:58 UTC; WDB
packets id 1 at 22:59 UTC).

## Operational notes

- After enabling a workers.dev subdomain, the address can answer Cloudflare
  error 1042 / 404 for ~a minute while it propagates. Expect it; don't
  diagnose it.
- Worker code and bindings are managed through the Cloudflare API via the
  connector; there is no wrangler project in any repo for these (yet — the
  implementation phase may choose to adopt one; if it does, it owns the
  worker source from then on).
- The pre-existing `wdb-bug-relay` worker (Report Bug) is separate and
  untouched by this setup.
