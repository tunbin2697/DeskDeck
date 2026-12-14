from __future__ import annotations

import asyncio
import json

DISCOVERY_MAGIC = b"DESKDECK_DISCOVER"


class _DiscoveryProtocol(asyncio.DatagramProtocol):
    def __init__(self, host_name: str, http_port: int) -> None:
        self._payload = json.dumps(
            {
                "service": "deskdeck",
                "name": host_name,
                "port": http_port,
                "version": "1.0",
            }
        ).encode("utf-8")
        self._transport: asyncio.DatagramTransport | None = None

    def connection_made(self, transport: asyncio.BaseTransport) -> None:
        self._transport = transport  # type: ignore[assignment]

    def datagram_received(self, data: bytes, addr: tuple[str, int]) -> None:
        if data.strip() == DISCOVERY_MAGIC and self._transport is not None:
            self._transport.sendto(self._payload, addr)


async def start_lan_discovery(
    host_name: str, http_port: int, discovery_port: int
) -> asyncio.DatagramTransport:
    loop = asyncio.get_running_loop()
    transport, _ = await loop.create_datagram_endpoint(
        lambda: _DiscoveryProtocol(host_name=host_name, http_port=http_port),
        local_addr=("0.0.0.0", discovery_port),
        allow_broadcast=True,
    )
    return transport
