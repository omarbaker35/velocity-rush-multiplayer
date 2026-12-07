import asyncio
import json
import logging

from multiplayer.networking.protocol import decode, encode
from multiplayer.state.hub import Hub
from shared.constants import events

log = logging.getLogger("multiplayer")
MAX_LINE = 8192


async def fanout(messages: list[dict], writers: dict) -> None:
    for item in messages:
        packet = encode(item["event"], item["payload"])
        for player_id in item["recipients"]:
            writer = writers.get(player_id)
            if writer is None:
                continue
            try:
                writer.write(packet)
                await writer.drain()
            except (ConnectionError, RuntimeError):
                log.info("dropped event for %s", player_id)


async def serve_client(hub: Hub, reader: asyncio.StreamReader, writer: asyncio.StreamWriter, writers: dict) -> None:
    player_id = None
    try:
        while True:
            line = await reader.readline()
            if not line:
                break
            if len(line) > MAX_LINE:
                writer.write(encode("error", {"code": "too_large", "message": "Event line is too large."}))
                await writer.drain()
                break
            try:
                event, payload = decode(line)
            except (UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
                writer.write(encode("error", {"code": "bad_event", "message": str(exc)}))
                await writer.drain()
                continue
            if event == events.PLAYER_CONNECT:
                messages = hub.connect(payload.get("player_id"), payload.get("name"), payload.get("token"))
                if messages and messages[0]["event"] == events.PLAYER_CONNECT:
                    player_id = messages[0]["payload"]["player_id"]
                    writers[player_id] = writer
                await fanout(messages, writers)
                continue
            if player_id is None:
                writer.write(encode("error", {"code": "not_connected", "message": "Send player:connect first."}))
                await writer.drain()
                continue
            await fanout(hub.handle(player_id, event, payload), writers)
    finally:
        if player_id and writers.get(player_id) is writer:
            writers.pop(player_id, None)
            await fanout(hub.disconnect(player_id), writers)
        writer.close()
        try:
            await writer.wait_closed()
        except ConnectionError:
            pass


async def start(host: str, port: int) -> asyncio.Server:
    hub = Hub()
    writers: dict = {}

    async def client(reader, writer):
        await serve_client(hub, reader, writer, writers)

    server = await asyncio.start_server(client, host, port)
    sockets = ", ".join(str(sock.getsockname()) for sock in server.sockets or [])
    log.info("event server listening on %s", sockets)
    return server


def run(host: str, port: int) -> None:
    async def _main() -> None:
        server = await start(host, port)
        async with server:
            await server.serve_forever()

    asyncio.run(_main())
