# devdocs-mcp Image

Buildet den vendored devdocs-mcp-Fork (Doku-Suche über devdocs.io mit
FAISS-Semantik-Suche) mit CPU-torch — CUDA-Wheels wären ~6 GB, so sind es
~1–2 GB. Docs-Cache (Bundles, SQLite, FAISS-Index, Embedding-Modell) liegt
unter `/data` (XDG_CACHE_HOME/XDG_CONFIG_HOME) und wird im K8s-Deployment
als PVC gemountet (`k3s/agentgateway/mcp/docs/devdocs.yaml`).

Voraussetzung für den HTTP-Transport: der Patch in
`src/devdocs_mcp/__main__.py` (`--transport http` → `run_streamable_http_async`).

Lokal testen:

```bash
podman build -t devdocs-mcp:test devdocs-mcp/
mkdir -p /tmp/ddcache
podman run --rm -p 18000:8000 -v /tmp/ddcache:/data devdocs-mcp:test
curl -sf -X POST http://127.0.0.1:18000/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"t","version":"0"}}}' \
  | head -5
```
