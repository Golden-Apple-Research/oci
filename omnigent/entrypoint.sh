#!/bin/sh
# RackNerd boot shim for the omnigent server.
#
# Mirrors deploy/cloudflare/src/entrypoint.sh but for the plain-Postgres + R2
# racknerd deployment. Derives the server config.yaml from environment so the
# Cloudflare AI Gateway (LLM) block is active ONLY when its vars are present —
# the container boots fine before the gateway is configured, then picks it up on
# the next restart once OMNIGENT_LLM_BASE_URL is set. SSO/OIDC needs no config
# file at all: it is pure env, read by the server directly.
#
# The generated file lives on ephemeral container disk (durable state is in
# Postgres + R2, never here). Values are written literally (already resolved by
# the shell), so there are no ${VAR} placeholders to fail expansion at parse time.
set -eu

# CONFIG=/tmp/omnigent-config.yaml
CONFIG=/config
# Build the config incrementally; each block appends only when its env is set.
NEED_CONFIG=0
: > "$CONFIG"

# ── llm: — Cloudflare AI Gateway (Workers AI via the unified /compat endpoint) ──
# OMNIGENT_LLM_BASE_URL set ⇒ write the llm: block. The /compat endpoint carries
# the gateway id in the URL (no cf-aig-gateway-id header), and the gateway MUST be
# unauthenticated (cfos-ai: authentication=false) because this block can only send
# a plain Authorization: Bearer <key> — not the cf-aig-authorization header an
# authenticated gateway would demand.
if [ -n "${OMNIGENT_LLM_BASE_URL:-}" ]; then
  MODEL="${OMNIGENT_LLM_MODEL:-workers-ai/@cf/meta/llama-3.3-70b-instruct-fp8-fast}"
  TIMEOUT="${OMNIGENT_LLM_REQUEST_TIMEOUT:-300}"
  {
    echo "# Generated at container boot from OMNIGENT_LLM_* env vars."
    echo "# Route omnigent's model calls through the Cloudflare AI Gateway."
    echo "llm:"
    echo "  model: '${MODEL}'"
    echo "  connection:"
    echo "    base_url: '${OMNIGENT_LLM_BASE_URL}'"
    echo "    api_key: '${OMNIGENT_LLM_API_KEY:-}'"
    echo "  request_timeout: ${TIMEOUT}"
  } >> "$CONFIG"
  NEED_CONFIG=1
fi

# ── sandbox: — managed cloud sandbox host (provider: modal) ──
# OMNIGENT_SANDBOX_PROVIDER set (e.g. "modal") ⇒ let the server spawn runner
# hosts on that provider instead of requiring `omnigent host`. server_url is the
# PUBLIC omnigent URL the spawned host dials back into (derived from
# OMNIGENT_DOMAIN).
if [ -n "${OMNIGENT_SANDBOX_PROVIDER:-}" ]; then
  SERVER_URL="${OMNIGENT_SANDBOX_SERVER_URL:-https://${OMNIGENT_DOMAIN:-}}"
  {
    echo "# Managed cloud sandbox host — server spawns runners on this provider."
    echo "sandbox:"
    echo "  provider: '${OMNIGENT_SANDBOX_PROVIDER}'"
    echo "  server_url: '${SERVER_URL}'"
    if [ "${OMNIGENT_SANDBOX_PROVIDER}" = "modal" ]; then
      if [ -n "${OMNIGENT_MODAL_IMAGE:-}" ]; then
        echo "    image: '${OMNIGENT_MODAL_IMAGE}'"
      fi
      if [ -n "${OMNIGENT_MODAL_SECRETS:-}" ]; then
        echo "    secrets: [${OMNIGENT_MODAL_SECRETS}]"
      fi
    fi
  } >> "$CONFIG"
  NEED_CONFIG=1
fi

if [ "$NEED_CONFIG" = "1" ]; then
  export OMNIGENT_CONFIG="$CONFIG"
fi

# Hand off to the server image's real OSS entrypoint (deploy/docker/entrypoint.py):
# it resolves config, runs Alembic migrations against DATABASE_URL (Postgres),
# wires the R2 artifact store, and boots uvicorn on :8000.
exec python /app/entrypoint.py
