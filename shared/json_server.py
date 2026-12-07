"""Small JSON HTTP server shared by the local Python modules."""

from __future__ import annotations

import json
import logging
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from typing import Callable
from urllib.parse import urlparse

from shared.contracts.errors import error_body

Handler = Callable[[str, str, dict | None, dict], tuple[int, dict]]


def serve(handler: Handler, host: str, port: int, logger: logging.Logger | None = None) -> None:
    log = logger or logging.getLogger("json_server")

    class JsonHandler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def do_GET(self) -> None:
            self._dispatch("GET")

        def do_POST(self) -> None:
            self._dispatch("POST")

        def do_OPTIONS(self) -> None:
            self._send(204, {})

        def log_message(self, fmt: str, *args) -> None:
            log.info("%s - %s", self.address_string(), fmt % args)

        def _dispatch(self, method: str) -> None:
            length = int(self.headers.get("Content-Length", "0") or 0)
            raw = self.rfile.read(length) if length else b""
            body = None
            if raw:
                try:
                    body = json.loads(raw.decode("utf-8"))
                except json.JSONDecodeError:
                    self._send(400, error_body("invalid_json", "Request body is not valid JSON"))
                    return
            path = urlparse(self.path).path
            headers = {key.lower(): value for key, value in self.headers.items()}
            try:
                status, payload = handler(method, path, body, headers)
            except Exception:
                log.exception("unhandled error on %s %s", method, path)
                status, payload = 500, error_body("internal_error", "Internal server error")
            self._send(status, payload)

        def _send(self, status: int, payload: dict) -> None:
            data = b"" if status == 204 else json.dumps(payload).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(data)))
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Access-Control-Allow-Headers", "Content-Type, X-Player-Token")
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            self.end_headers()
            if data:
                self.wfile.write(data)

    server = ThreadingHTTPServer((host, port), JsonHandler)
    log.info("listening on %s:%s", host, port)
    server.serve_forever()
