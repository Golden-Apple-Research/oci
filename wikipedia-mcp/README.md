# wikipedia-mcp Image

Wikipedia-MCP-Server als Streamable-HTTP-Daemon aus dem gepinnten
PyPI-Paket (`wikipedia-mcp==2.0.1`, Upstream:
[Rudra-ravi/wikipedia-mcp](https://github.com/Rudra-ravi/wikipedia-mcp)).

Kein Registry-Image beim Upstream, und das Repo-Dockerfile startet stdio —
dieses Image ändert genau das: `--transport streamable-http --host ::`.
Deployment: `k3s/agentgateway/mcp/docs/wikipedia.yaml`.

Lokal testen:

```bash
podman build -t wikipedia-mcp:test wikipedia-mcp/
podman run --rm -p 18080:8080 wikipedia-mcp:test
curl -sf -X POST http://127.0.0.1:18080/mcp \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"t","version":"0"}}}' \
  | head -5
```
