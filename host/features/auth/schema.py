from __future__ import annotations

from dataclasses import dataclass
from typing import Any


@dataclass(frozen=True)
class TrustedDevice:
    device_id: str
    name: str
    token_hash: str
    created_at: str
    last_seen_at: str
    last_ip: str = ""
    client_id: str = ""

    def to_public_dict(self) -> dict[str, Any]:
        return {
            "deviceId": self.device_id,
            "name": self.name,
            "createdAt": self.created_at,
            "lastSeenAt": self.last_seen_at,
            "lastIp": self.last_ip,
        }

    def to_storage_dict(self) -> dict[str, Any]:
        return {
            "deviceId": self.device_id,
            "name": self.name,
            "tokenHash": self.token_hash,
            "createdAt": self.created_at,
            "lastSeenAt": self.last_seen_at,
            "lastIp": self.last_ip,
            "clientId": self.client_id,
        }


@dataclass(frozen=True)
class PairRequest:
    pin: str
    device_name: str = "DeskDeck Mobile"
    client_id: str = ""


@dataclass(frozen=True)
class PinState:
    pin: str
    expires_at_epoch: float
    ttl_seconds: int


def parse_pair_request(raw: Any) -> PairRequest:
    if not isinstance(raw, dict):
        raise ValueError("Expected JSON object")
    pin = raw.get("pin")
    if not isinstance(pin, str) or not pin.strip():
        raise ValueError("Field 'pin' is required")
    raw_name = str(raw.get("deviceName") or "DeskDeck Mobile").strip()
    safe_name = raw_name[:48] or "DeskDeck Mobile"
    client_id = str(raw.get("clientId") or "").strip()[:64]
    return PairRequest(pin=pin.strip(), device_name=safe_name, client_id=client_id)


def parse_trusted_device(raw: Any) -> TrustedDevice | None:
    if not isinstance(raw, dict):
        return None
    dev_id = str(raw.get("deviceId") or "").strip()
    token_hash = str(raw.get("tokenHash") or "").strip()
    if not dev_id or not token_hash:
        return None
    return TrustedDevice(
        device_id=dev_id,
        name=str(raw.get("name") or "Mobile Device")[:48],
        token_hash=token_hash,
        created_at=str(raw.get("createdAt") or ""),
        last_seen_at=str(raw.get("lastSeenAt") or ""),
        last_ip=str(raw.get("lastIp") or ""),
        client_id=str(raw.get("clientId") or ""),
    )
