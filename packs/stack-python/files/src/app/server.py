"""Serves the app over HTTP. `create_server(0)` picks a free port, which the end-to-end test uses.

The standard library server suits development, not production: put a production server or a web
framework here when the project chooses one.
"""

import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

from app.main import handle


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        status, body = handle("GET", urlsplit(self.path).path)
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


def create_server(port, host="127.0.0.1"):
    return ThreadingHTTPServer((host, port), Handler)


def main():
    server = create_server(int(os.environ.get("PORT", "8000")))
    print(f"listening on http://127.0.0.1:{server.server_port}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
