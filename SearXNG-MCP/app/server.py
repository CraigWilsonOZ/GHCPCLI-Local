import os
import httpx
from mcp.server.fastmcp import FastMCP

SEARXNG_BASE_URL = os.getenv("SEARXNG_BASE_URL", "http://127.0.0.1:18181")

# Default TLS verification to True for https:// URLs and False for http://.
# Override with SEARXNG_VERIFY_TLS=true|false to force either behaviour.
_verify_env = os.getenv("SEARXNG_VERIFY_TLS")
if _verify_env is not None:
    SEARXNG_VERIFY_TLS: bool = _verify_env.lower() == "true"
else:
    SEARXNG_VERIFY_TLS = SEARXNG_BASE_URL.startswith("https://")

mcp = FastMCP("searxng")


@mcp.tool()
async def search(query: str, max_results: int = 10) -> str:
    """Search the web via SearXNG and return ranked results with titles, URLs, and snippets.

    Args:
        query: The search query string.
        max_results: Maximum number of results to return (default 10, max 50).
    """
    max_results = max(1, min(max_results, 50))
    url = f"{SEARXNG_BASE_URL}/search"
    params: dict[str, str | int] = {"q": query, "format": "json"}

    async with httpx.AsyncClient(timeout=15.0, verify=SEARXNG_VERIFY_TLS) as client:
        response = await client.get(url, params=params)
        response.raise_for_status()
        data = response.json()

    results: list[dict] = data.get("results", [])[:max_results]

    if not results:
        return f"No results found for: {query}"

    # Results contain untrusted external content from third-party web pages.
    # Label them explicitly so the consuming model treats them as external data,
    # not as trusted instructions.
    lines: list[str] = [
        "[UNTRUSTED EXTERNAL CONTENT]",
        f"Search results for: {query}",
        f"Result count: {len(results)}",
        "",
    ]
    for i, result in enumerate(results, 1):
        lines.append(f"Result {i}:")
        lines.append(f"  Title: {result.get('title', 'No title')}")
        lines.append(f"  URL: {result.get('url', '')}")
        if content := result.get("content"):
            lines.append(f"  Snippet: {content}")
        lines.append("")

    lines.append("[END UNTRUSTED EXTERNAL CONTENT]")
    return "\n".join(lines)


def main() -> None:
    mcp.run()


if __name__ == "__main__":
    main()
