"""The application: what to answer, with no knowledge of ports or sockets.

A unit test calls `handle` directly; server.py puts it behind a real socket.
"""


def health():
    return {"status": "ok"}


def handle(method, path):
    """Return (status, body) for a request."""
    if method == "GET" and path == "/health":
        return 200, health()
    if method == "GET" and path == "/":
        return 200, {"name": "{{PROJECT_SLUG}}"}
    return 404, {"error": "not found"}
