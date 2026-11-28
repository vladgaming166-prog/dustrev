#!/usr/bin/env python3
"""DustRev server directory.

The game talks to this process over HTTP. Matches themselves stay on ENet.
A server is listed only while its host keeps sending heartbeats. Private
rooms are hidden from the public list and can be found by room code.

Run locally:
    python3 server/directory.py --host 127.0.0.1 --port 8787

Then set Directory URL in DustRev Settings to http://127.0.0.1:8787

To publish the directory on a machine other players can reach, bind a public
address and put that http://host:port URL in the game. This process does not
carry match traffic. Hosts still need UDP 7777 forwarded to the game.
"""

from __future__ import annotations

import argparse
import json
import secrets
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

TTL = 12.0
LOCK = threading.Lock()
SERVERS: dict[str, dict] = {}


def _now() -> float:
    return time.time()


def _public_row(row: dict) -> dict:
    return {
        "id": row["id"],
        "name": row["name"],
        "mode": row["mode"],
        "map": row["map"],
        "visibility": row["visibility"],
        "host": row["host"],
        "port": row["port"],
        "players": row["players"],
        "max_players": row["max_players"],
        "status": "online" if _now() - row["last_seen"] <= TTL else "offline",
        "last_seen": int(row["last_seen"]),
    }


def _alive(row: dict) -> bool:
    return _now() - float(row["last_seen"]) <= TTL


def _token_ok(row: dict, body: dict) -> bool:
    given = str(body.get("token", ""))
    expected = str(row.get("token", ""))
    if len(given) != len(expected) or expected == "":
        return False
    return secrets.compare_digest(given, expected)


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt: str, *args) -> None:
        print("[directory] " + (fmt % args))

    def _read_json(self) -> dict:
        length = int(self.headers.get("Content-Length", "0") or 0)
        if length <= 0:
            return {}
        raw = self.rfile.read(length)
        try:
            data = json.loads(raw.decode("utf-8"))
        except json.JSONDecodeError:
            return {}
        return data if isinstance(data, dict) else {}

    def _send(self, code: int, payload: dict) -> None:
        body = json.dumps(payload).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        if parsed.path == "/v1/servers":
            query = parse_qs(parsed.query)
            needle = (query.get("q", [""])[0] or "").strip().lower()
            mode = (query.get("mode", [""])[0] or "").strip().lower()
            with LOCK:
                rows = []
                for row in SERVERS.values():
                    if row["visibility"] != "public" or not _alive(row):
                        continue
                    if mode and mode not in ("any", "") and row["mode"] != mode:
                        continue
                    if needle and needle not in row["name"].lower():
                        continue
                    rows.append(_public_row(row))
            self._send(200, {"servers": rows})
            return
        if parsed.path.startswith("/v1/rooms/"):
            code = parsed.path.split("/")[-1].strip().upper()
            with LOCK:
                for row in SERVERS.values():
                    if row["code"] == code and _alive(row):
                        self._send(200, _public_row(row) | {"code": row["code"]})
                        return
            self._send(404, {"error": "No online server is using that room code."})
            return
        self._send(404, {"error": "Not found."})

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        body = self._read_json()
        if parsed.path == "/v1/servers":
            name = str(body.get("name", "")).strip()
            mode = str(body.get("mode", "duel")).strip().lower()
            visibility = "public" if str(body.get("visibility", "")).lower() == "public" else "private"
            host = str(body.get("host", "")).strip()
            try:
                port = int(body.get("port", 0))
                players = int(body.get("players", 1))
                maximum = int(body.get("max_players", 2))
            except (TypeError, ValueError):
                self._send(400, {"error": "Player counts and port must be numbers."})
                return
            code = str(body.get("code", "")).strip().upper()
            if len(name) < 3 or len(name) > 24:
                self._send(400, {"error": "Server name must be 3 to 24 characters."})
                return
            if not host or port < 1 or port > 65535:
                self._send(400, {"error": "A reachable host and UDP port are required."})
                return
            if len(code) != 6:
                self._send(400, {"error": "Room code must be 6 characters."})
                return
            with LOCK:
                for row in SERVERS.values():
                    if row["code"] == code and _alive(row):
                        self._send(409, {"error": "That room code is already in use."})
                        return
                server_id = secrets.token_hex(8)
                token = secrets.token_hex(16)
                SERVERS[server_id] = {
                    "id": server_id,
                    "token": token,
                    "name": name,
                    "mode": mode,
                    "map": str(body.get("map", "dust")),
                    "visibility": visibility,
                    "code": code,
                    "host": host,
                    "port": port,
                    "players": players,
                    "max_players": maximum,
                    "last_seen": _now(),
                }
            self._send(200, {"id": server_id, "token": token})
            return
        if parsed.path.startswith("/v1/servers/") and parsed.path.endswith("/heartbeat"):
            server_id = parsed.path.split("/")[3]
            with LOCK:
                row = SERVERS.get(server_id)
                if row is None or not _token_ok(row, body):
                    self._send(403, {"error": "Unknown server."})
                    return
                try:
                    row["players"] = int(body.get("players", row["players"]))
                except (TypeError, ValueError):
                    pass
                row["last_seen"] = _now()
                listed = _public_row(row)
            self._send(200, listed)
            return
        self._send(404, {"error": "Not found."})

    def do_DELETE(self) -> None:
        parsed = urlparse(self.path)
        body = self._read_json()
        if not parsed.path.startswith("/v1/servers/"):
            self._send(404, {"error": "Not found."})
            return
        server_id = parsed.path.split("/")[3]
        with LOCK:
            row = SERVERS.get(server_id)
            if row is None or not _token_ok(row, body):
                self._send(403, {"error": "Unknown server."})
                return
            del SERVERS[server_id]
        self._send(200, {"ok": True})


def main() -> None:
    parser = argparse.ArgumentParser(description="DustRev server directory")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8787)
    args = parser.parse_args()
    server = ThreadingHTTPServer((args.host, args.port), Handler)
    print("DustRev directory on http://%s:%d" % (args.host, args.port))
    server.serve_forever()


if __name__ == "__main__":
    main()
