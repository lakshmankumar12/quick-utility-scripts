#!/usr/bin/env python3
"""Relay 0.0.0.0:9223 -> 127.0.0.1:9222 so Chrome's CDP (localhost-only) is reachable from outside the container."""
import asyncio

LISTEN = ("0.0.0.0", 9223)
TARGET = ("127.0.0.1", 9222)


async def pipe(reader, writer):
    try:
        while data := await reader.read(65536):
            writer.write(data)
            await writer.drain()
    except (ConnectionError, asyncio.CancelledError):
        pass
    finally:
        writer.close()


async def handle(client_r, client_w):
    try:
        up_r, up_w = await asyncio.open_connection(*TARGET)
    except OSError:
        client_w.close()
        return
    await asyncio.gather(pipe(client_r, up_w), pipe(up_r, client_w))


async def main():
    server = await asyncio.start_server(handle, *LISTEN)
    async with server:
        await server.serve_forever()


asyncio.run(main())
