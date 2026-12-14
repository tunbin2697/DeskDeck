from __future__ import annotations

import hmac
import json
import time
from pathlib import Path
from typing import Any

from host.features.auth.core import (
    generate_device_id,
    generate_device_token,
    generate_rotating_pin,
    hash_token,
    verify_token_hash,
)
from host.features.auth.schema import (
    PinState,
    TrustedDevice,
    parse_trusted_device,
)

DEFAULT_PIN_TTL_SEC = 300


class AuthService:
    """Manages rotating 6-digit pairing PIN and SHA-256 hashed Trusted Device tokens."""

    def __init__(
        self,
        *,
        legacy_token: str,
        initial_pin: str | None = None,
        storage_path: Path | None = None,
        pin_ttl_seconds: int = DEFAULT_PIN_TTL_SEC,
        rotate_pin_on_pair: bool = True,
    ) -> None:
        self._legacy_token = legacy_token
        self._storage_path = storage_path
        self._pin_ttl = max(30, int(pin_ttl_seconds))
        self._rotate_on_pair = rotate_pin_on_pair
        self._pin_state = PinState(
            pin=initial_pin or generate_rotating_pin(),
            expires_at_epoch=time.time() + self._pin_ttl,
            ttl_seconds=self._pin_ttl,
        )
        self._devices: dict[str, TrustedDevice] = {}
        self._load_devices()

    @property
    def extension_token(self) -> str:
        return self._legacy_token

    def get_pin_info(self) -> dict[str, Any]:
        now = time.time()
        if now >= self._pin_state.expires_at_epoch:
            self.rotate_pin()
        remaining = max(0, int(round(self._pin_state.expires_at_epoch - time.time())))
        return {
            "pin": self._pin_state.pin,
            "expiresInSeconds": remaining,
            "ttlSeconds": self._pin_state.ttl_seconds,
        }

    def rotate_pin(self) -> str:
        new_pin = generate_rotating_pin()
        self._pin_state = PinState(
            pin=new_pin,
            expires_at_epoch=time.time() + self._pin_ttl,
            ttl_seconds=self._pin_ttl,
        )
        return new_pin

    def verify_pin_and_issue_device(
        self,
        candidate_pin: str,
        device_name: str,
        client_ip: str = "",
        client_id: str = "",
    ) -> tuple[str, TrustedDevice] | None:
        current = self.get_pin_info()["pin"]
        if not hmac.compare_digest(candidate_pin.strip(), current):
            return None

        raw_token = generate_device_token()
        now_str = time.strftime("%Y-%m-%d %H:%M:%S")
        clean_name = device_name[:48] or "DeskDeck Mobile"

        # Deduplicate: reuse existing device slot if same clientId or same (name, ip)
        existing_id: str | None = None
        for dev_id, dev in list(self._devices.items()):
            if client_id and dev.client_id and dev.client_id == client_id:
                existing_id = dev_id
                break
            if (not client_id or not dev.client_id) and client_ip and dev.last_ip == client_ip and dev.name == clean_name:
                existing_id = dev_id
                break

        target_id = existing_id or generate_device_id()
        created_at = self._devices[target_id].created_at if target_id in self._devices else now_str
        device = TrustedDevice(
            device_id=target_id,
            name=clean_name,
            token_hash=hash_token(raw_token),
            created_at=created_at,
            last_seen_at=now_str,
            last_ip=client_ip,
            client_id=client_id,
        )
        self._devices[device.device_id] = device
        self._save_devices()
        if self._rotate_on_pair:
            self.rotate_pin()
        return raw_token, device

    def verify_bearer_token(self, candidate: str, client_ip: str = "") -> bool:
        if not candidate:
            return False
        if self._legacy_token and hmac.compare_digest(candidate, self._legacy_token):
            return True
        for dev_id, dev in list(self._devices.items()):
            if verify_token_hash(candidate, dev.token_hash):
                updated = TrustedDevice(
                    device_id=dev.device_id,
                    name=dev.name,
                    token_hash=dev.token_hash,
                    created_at=dev.created_at,
                    last_seen_at=time.strftime("%Y-%m-%d %H:%M:%S"),
                    last_ip=client_ip or dev.last_ip,
                    client_id=dev.client_id,
                )
                self._devices[dev_id] = updated
                return True
        return False

    def list_trusted_devices(self) -> list[dict[str, Any]]:
        return [d.to_public_dict() for d in self._devices.values()]

    def revoke_device(self, device_id: str) -> bool:
        removed = self._devices.pop(device_id, None)
        if removed is None:
            return False
        self._save_devices()
        return True

    def _load_devices(self) -> None:
        if self._storage_path is None or not self._storage_path.exists():
            return
        try:
            raw = json.loads(self._storage_path.read_text(encoding="utf-8"))
            if isinstance(raw, list):
                for item in raw:
                    parsed = parse_trusted_device(item)
                    if parsed is not None:
                        self._devices[parsed.device_id] = parsed
        except Exception:
            pass

    def _save_devices(self) -> None:
        if self._storage_path is None:
            return
        try:
            self._storage_path.parent.mkdir(parents=True, exist_ok=True)
            payload = [d.to_storage_dict() for d in self._devices.values()]
            self._storage_path.write_text(
                json.dumps(payload, indent=2, ensure_ascii=False),
                encoding="utf-8",
            )
        except OSError:
            pass
