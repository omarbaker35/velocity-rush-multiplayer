# Ring Rush — Security Model & Audit

## Principles (from the project brief, all enforced)

| Requirement | How |
|---|---|
| No LLM keys in the client | ORBIT calls only `/v1/ai/chat`; the backend holds `ANTHROPIC_API_KEY`. `grep` of `game/` finds no keys; release packs contain only `config/*.cfg` URLs. |
| No DB credentials in the client | The client talks HTTPS/JSON to the API only. |
| Never trust client scores / results | Online results come from the authoritative game server and are re-validated and **re-scored** by the backend; solo runs are re-scored, plausibility-checked and stored `verified=false` on a separate board. |
| No hardcoded secrets | All secrets come from env/secret store; `dev-secrets.ts` generates random local ones; `.gitignore` excludes env files; production config rejects placeholders, short or reused secrets. |
| No sensitive data in logs | pino redaction of auth headers, server key, cookies, passwords, tokens, tickets, AI messages; AI route logs metadata only. |
| No dev credentials in production | Staging/production refuse `dev-`/`change-me`/… secrets and localhost databases; env templates contain only `<generate>` placeholders (which fail validation). |

## Threat model and controls

**Accounts & sessions** — scrypt (N=32768) password hashes; uniform login errors and a dummy hash
for unknown users (no enumeration/timing oracle); per-IP and per-account login throttles; HS256 JWT
with pinned header (rejects `alg:none`/other algs), 15 min lifetime; refresh tokens stored hashed,
rotated on use, reuse revokes the family (theft detection); logout revokes the family; banned users
blocked at login/refresh.

**API abuse** — zod validation on every body/param; 64 KB body limit; PostgreSQL-backed per-endpoint
limits (shared across replicas) on every write and on expensive reads; an in-memory per-IP flood
guard (600/min) in front; generic 500s; security headers (nosniff, frame-deny, no-referrer, HSTS in
production); parameterised SQL everywhere (no string-built queries).

**Game server** — server-authoritative simulation; join requires an HMAC ticket bound to user, room
and expiry (constant-time compare, length-bounded, quiet JSON parsing so garbage can't flood logs);
unauthenticated connections dropped after 5 s; inputs limited to 4 frames/packet, valid bitmasks,
a sequence window and ~1 frame/tick rate budget (speed-hack resistant); host-only lobby actions;
all server → client RPCs authority-only.

**Server ↔ backend** — `X-Server-Key` (constant-time). A server may only report results for a room
allocated to it, only for users that held tickets for that room, with valid placements and physically
plausible numbers (ring/enemy totals, minimum route time from the level geometry, time limit);
idempotent on `(room, startedAt)`.

**AI assistant** — authenticated; per-minute limit; daily message and token budgets (lower for
guests); output token cap and timeouts; input size limits; whitelisted, typed game context (no free
text from the client reaches the system prompt); refusals and truncation detected via `stop_reason`;
chat rendering escapes BBCode so model output can't inject UI markup; content never logged.

**Supply chain** — lockfile + `npm ci`; `npm audit` in CI; Godot binaries and export templates
verified against pinned SHA-512 sums; containers run as non-root; no secrets baked into images.

## Audit findings (this release) and fixes

| # | Finding | Severity | Fix | Verified by |
|---|---|---|---|---|
| 1 | `/profile/upgrade` ran scrypt with no throttle (CPU/memory exhaustion) | High | 5/h per account + 10/h per IP | `abuse limits` backend test |
| 2 | Silent ENet connections could hold all server slots | Medium | 5 s hello deadline | manual raw-ENet probe: dropped after 5.0 s |
| 3 | `JSON.parse_string` on network/ticket input printed engine errors (log flooding) | Low | `JsonUtil.parse` (quiet) everywhere | server pack against unreachable backend: clean logs |
| 4 | Rename and room-list endpoints unthrottled | Low | 10/h, 60/min | backend tests |
| 5 | No coarse flood protection before DB-backed limiters | Low | per-IP in-memory guard | `abuse limits` backend test |
| 6 | Metrics hook scoped to its plugin (missed all routes) | Low (observability) | installed on root | `metrics` backend test |
| 7 | Reconnect reused the original (expired) ticket → reconnect impossible after 60 s | High (availability) | fresh ticket from backend per attempt | e2e reconnect scenario |
| 8 | After reconnect the server ignored the client's restarted input sequence (constant rubber-banding) and identity changed with the peer id | High (gameplay) | sequence-restart adoption; stable match ids | netcode unit test + e2e (≤ 30 corrections) |
| 9 | Released rooms were handed back to idle servers as "assignments" (false "servers busy") | Medium (availability) | `adopted_at`; close released rooms | backend test + back-to-back e2e |
| 10 | Release exports omitted level maps (every exported build had empty levels) | Critical (release) | include filter + `--check-content` gate in CI and Docker build | Docker e2e race |

## Residual risks / recommendations

* Solo time-attack runs are client-reported by nature: they're plausibility-checked and labelled
  unverified, never mixed with ranked results. Server-side replay validation would harden this further.
* No client anti-tamper; online play doesn't need it (authoritative server), solo play is unranked.
* Put the API behind TLS (reverse proxy / load balancer), block `/internal/*` and `/metrics` publicly,
  and set `TRUST_PROXY=true` there so per-IP limits see real client addresses.
* Rotate `SERVER_API_KEY` / `MATCH_TICKET_SECRET` by deploying backend and game servers together
  (tickets live ≤ 60 s, so rotation disruption is brief); rotating `JWT_SECRET` signs everyone out.
* Email is stored but not verified; there is no password-reset flow yet.
