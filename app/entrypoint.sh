#!/bin/sh
# Start the side processes, then run the MCP server in the foreground.
set -e
if [ "$MODEL_WORKER" = "true" ] && [ -f /models/lab-model.safetensors ]; then
  /opt/ai-libs/bin/python /app/model_worker.py &
fi
if [ "$REFERENCE_MCP" = "true" ]; then
  # stdio MCP servers stay alive while stdin is open
  sleep infinity | /opt/mcp/bin/mcp-server-time &
  sleep infinity | /opt/mcp/bin/mcp-server-fetch &
fi
if [ "$RUNTIME_TRIGGERS" = "true" ]; then
  python /app/runtime_triggers.py &
fi
exec /opt/mcp/bin/python /app/server.py
