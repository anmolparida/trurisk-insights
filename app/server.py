"""Minimal MCP server (streamable HTTP on :8000) so a real MCP server process runs.

Tools are harmless on purpose: the container is meant to be publicly exposed.
"""
import os
import platform
from datetime import datetime, timezone

from mcp.server.fastmcp import FastMCP

mcp = FastMCP("trurisk-insights-lab", host="0.0.0.0", port=int(os.getenv("PORT", "8000")))


@mcp.tool()
def ping() -> str:
    """Health check."""
    return "pong"


@mcp.tool()
def server_time() -> str:
    """Current UTC time."""
    return datetime.now(timezone.utc).isoformat()


@mcp.tool()
def list_models() -> list[str]:
    """List model files baked into the image."""
    found = []
    for root, _, files in os.walk("/models"):
        found += [os.path.join(root, f) for f in files if f.endswith((".safetensors", ".gguf", ".bin"))]
    return sorted(found)


@mcp.resource("lab://info")
def info() -> str:
    return f"trurisk-insights lab on {platform.platform()}"


if __name__ == "__main__":
    mcp.run(transport="streamable-http")
